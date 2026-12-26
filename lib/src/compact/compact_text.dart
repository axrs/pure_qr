import 'dart:typed_data';

import 'package:pure_qr/src/compact/compact_format.dart';
import 'package:pure_qr/src/compact/compact_layout.dart';
import 'package:pure_qr/src/compact/compact_version.dart';
import 'package:pure_qr/src/compact/compact_words.dart';
import 'package:pure_qr/src/info.dart';
import 'package:pure_qr/src/masks.dart';
import 'package:pure_qr/src/payload.dart';
import 'package:pure_qr/src/rs.dart';

/// The largest number of words for the error correction with which two of them must stay for the check.
///
/// A small code has few of these words. Without the check, damage can give a wrong text.
const _maxCheckedWords = 8;

/// Returns the text of the modules of a code, or `null` if there is too much damage.
///
/// The function [isDark] gives the color of a module.
String? readCompactText(CompactInfo info, bool Function(CompactModule module) isDark) {
  final (:version, :ecc, :mask) = info;
  final pattern = patterns[qrMaskOf(version.format, mask)];
  final bits = [
    for (final module in CompactLayout.of(version).positions) isDark(module) == pattern(module.x, module.y) ? 0 : 1,
  ];
  // In M1 and M3, the last word of the data has only 4 bits. The other 4 are 0.
  if (version.hasHalfWord) bits.insertAll(version.dataBitsOf(ecc), const [0, 0, 0, 0]);
  final words = Uint8List(version.words);
  for (var i = 0; i < 8 * words.length; i++) {
    words[i >> 3] |= bits[i] << (7 - (i & 7));
  }
  final data = _repair(words, version, ecc);
  // The words of an area with one color are correct, but it is not a code.
  return data == null || data.every((word) => word == 0) ? null : _textOf(data, version, version.dataBitsOf(ecc));
}

/// Returns the correct words with data, or `null` if there is too much damage.
Uint8List? _repair(Uint8List words, CompactVersion version, ErrorCorrection? ecc) {
  final (:correctionWords, :count) = version.levels[ecc]!;
  final dataWords = version.dataWordsOf(ecc);
  final lengths = blockLengthsOf(dataWords, count: count);
  final spare = correctionWords <= _maxCheckedWords ? 2 : 0;
  final data = Uint8List(dataWords);
  for (var block = 0, start = 0; block < count; start += lengths[block++]) {
    final own = Uint8List.fromList([
      for (var i = 0; i < lengths[block]; i++) words[_positionOf(i, block, lengths)],
      for (var i = 0; i < correctionWords; i++) words[dataWords + i * count + block],
    ]);
    final correct = Rs(eccWords: correctionWords).decode(own);
    if (correct == null) return null;
    final errors = correct.indexed.where((entry) => entry.$2 != own[entry.$1]).length;
    if (2 * errors > correctionWords - spare) return null;
    data.setRange(start, start + lengths[block], correct);
  }
  return data;
}

/// Returns the position of the word [i] of a [block]. The words of the blocks are in turn, and the first blocks can have
/// one word less.
int _positionOf(int i, int block, List<int> lengths) =>
    i < lengths.first ? i * lengths.length + block : i * lengths.length + block - lengths.indexOf(lengths.last);

/// Returns the text of the first [end] bits of [data]. Returns `null` if they are not correct, or if they have kanji.
String? _textOf(Uint8List data, CompactVersion version, int end) {
  final text = StringBuffer();
  int? position = 0;
  while (position != null && position + version.modeBits < end) {
    final part = _readPart(data, version, at: position, end: end);
    if (part == null) return null;
    text.write(part.text);
    position = part.next;
  }
  return text.isEmpty ? null : text.toString();
}

/// The text of one part of the data, and the position of the next mode indicator. The position is `null` after the last
/// part.
typedef _Part = ({String text, int? next});

const _Part _lastPart = (text: '', next: null);

/// Reads the part with the mode indicator at the bit [at]. Returns `null` if the part is not valid.
_Part? _readPart(Uint8List data, CompactVersion version, {required int at, required int end}) {
  final CompactVersion(:modeBits, :format) = version;
  final mode = readBits(data, at: at, length: modeBits);
  // The terminator of an rMQR code has the mode 0. That of a Micro QR code has no characters.
  if (mode == 0 && format == .rectangular) return _lastPart;
  final type = version.typeOf(mode);
  final start = at + modeBits;
  if (type == null) return null;
  if (type == .eci) {
    final length = eciLength(data, at: start);
    return length == null ? null : (text: '', next: start + length);
  }
  final countBits = version.countBitsOf(type)!;
  final count = start + countBits > end ? 0 : readBits(data, at: start, length: countBits);
  if (count == 0) return _lastPart;
  final segment = PayloadSegment(mode: type, start: start + countBits, count: count);
  final text = segment.end > end ? null : segment.readText(data);
  return text == null ? null : (text: text, next: segment.end);
}
