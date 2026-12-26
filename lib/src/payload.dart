import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_qr/src/debug.dart';
import 'package:pure_qr/src/info.dart';

const _modeBits = 4;

/// The mode indicator after the last segment.
const _terminator = 0;

/// Returns the text of the corrected [data] of a code.
///
/// Returns `null` if the data is too short, has a value that is not valid, or has a kanji segment.
String? decodePayload(Uint8List data, {required int version}) {
  qrLog(() => 'decodePayload: version=$version, dataLen=${data.length}');
  final text = StringBuffer();
  int? position = 0;
  while (position != null && position + _modeBits <= data.length * 8) {
    final part = _readPart(data, at: position, version: version, isFirst: text.isEmpty);
    if (part == null) return null;
    text.write(part.text);
    position = part.next;
  }
  return text.toString();
}

/// The text of one part of the data, and the position of the next mode indicator. The position is `null` after the
/// last part.
typedef _Part = ({String text, int? next});

/// Reads the part with the mode indicator at the bit [at]. Returns `null` if the part is not valid.
_Part? _readPart(Uint8List data, {required int at, required int version, required bool isFirst}) {
  final indicator = readBits(data, at: at, length: _modeBits);
  final mode = QrInfo.modeFromBits(QrInfo.bin(indicator, _modeBits));
  final start = at + _modeBits;
  return switch (mode) {
    // If the first indicator is not known, the data is not the data of a code.
    null => isFirst && indicator != _terminator ? null : (text: '', next: null),
    .kanji => null,
    .eci => switch (eciLength(data, at: start)) {
      final length? => (text: '', next: start + length),
      null => null,
    },
    .numeric || .alphanumeric || .byte => _readSegment(data, mode: mode, at: start, version: version),
  };
}

/// Reads the segment of [mode] with the number of characters at the bit [at].
_Part? _readSegment(Uint8List data, {required EncodingType mode, required int at, required int version}) {
  final countBits = QrInfo.lengthBits(version: version, type: mode);
  if (!hasBits(data, at + countBits)) return (text: '', next: null);
  final count = readBits(data, at: at, length: countBits);
  final segment = PayloadSegment(mode: mode, start: at + countBits, count: count);
  final text = segment.readText(data);
  return text == null ? null : (text: text, next: segment.end);
}

/// Returns the number of bits of the ECI designator, or `null` if the data is too short. The decoder does not use its
/// value.
int? eciLength(Uint8List data, {required int at}) {
  if (!hasBits(data, at + 8)) return null;
  final length = switch (readBits(data, at: at, length: 8)) {
    < 0x80 => 8,
    < 0xC0 => 16,
    _ => 24,
  };
  return hasBits(data, at + length) ? length : null;
}

/// A part of the data with one encoding mode.
final class PayloadSegment {
  /// Creates the part from the position and the number of its characters.
  const PayloadSegment({required this.mode, required this.start, required this.count});

  /// The encoding mode.
  final EncodingType mode;

  /// The first bit after the number of characters.
  final int start;

  /// The number of characters, or of bytes.
  final int count;

  /// The number of bits for a group of 0, 1, 2 or more characters. The last element is for a full group.
  List<int> get _groupLengths => switch (mode) {
    .numeric => const [0, 4, 7, 10],
    .alphanumeric => const [0, 6, 11],
    .byte => const [0, 8],
    .kanji => const [0, 13],
    .eci => const [0],
  };

  /// The position after the last bit.
  int get end {
    final lengths = _groupLengths;
    final size = lengths.length - 1;
    return start + count ~/ size * lengths.last + lengths[count % size];
  }

  /// Returns the text of the segment, or `null` if the data is too short or has a value that is not valid.
  String? readText(Uint8List data) {
    if (!hasBits(data, end)) return null;
    final groups = _readGroups(data);
    return switch (mode) {
      .numeric => groups.map((group) => '${group.value}'.padLeft(group.size, '0')).join(),
      .alphanumeric => _lettersOf(groups),
      .byte || .kanji || .eci => _toText([for (final group in groups) group.value]),
    };
  }

  Iterable<({int value, int size})> _readGroups(Uint8List data) sync* {
    final lengths = _groupLengths;
    var position = start;
    for (var left = count; left > 0; left -= lengths.length - 1) {
      final size = math.min(left, lengths.length - 1);
      yield (value: readBits(data, at: position, length: lengths[size]), size: size);
      position += lengths[size];
    }
  }
}

/// Returns the letters of [groups], or `null` if a value is not a letter of the alphabet.
String? _lettersOf(Iterable<({int value, int size})> groups) {
  const alphabet = QrInfo.alphanumericAlphabet;
  final letters = StringBuffer();
  for (final (:value, :size) in groups) {
    final indexes = [if (size == 2) value ~/ alphabet.length, if (size == 2) value % alphabet.length else value];
    if (indexes.first >= alphabet.length) return null;
    letters.writeAll(indexes.map((index) => alphabet[index]));
  }
  return letters.toString();
}

/// Returns the text of [bytes] as UTF-8, or as Latin-1 if it is not valid UTF-8.
String _toText(List<int> bytes) {
  try {
    return utf8.decode(bytes);
  } on FormatException catch (_) {
    return .fromCharCodes(bytes);
  }
}

/// Returns the value of [length] bits at the bit [at]. Make sure that [data] has the bits, with [hasBits].
int readBits(Uint8List data, {required int at, required int length}) {
  var value = 0;
  for (var bit = at; bit < at + length; bit++) {
    value = (value << 1) | ((data[bit >> 3] >> (7 - (bit & 7))) & 1);
  }
  return value;
}

/// Returns `true` if [data] has the bits before the bit [end].
bool hasBits(Uint8List data, int end) => end <= data.length * 8;
