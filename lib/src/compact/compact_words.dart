import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_qr/src/compact/compact_version.dart';
import 'package:pure_qr/src/encoder.dart';
import 'package:pure_qr/src/info.dart';
import 'package:pure_qr/src/rs.dart';
import 'package:pure_qr/src/segment.dart';

/// Returns `true` if [segment] fits in a code of [version] with [ecc].
bool fitsCompact(Segment segment, CompactVersion version, ErrorCorrection? ecc) {
  final countBits = version.countBitsOf(segment.type);
  if (countBits == null || segment.values.length >= 1 << countBits) return false;
  return version.modeBits + countBits + segment.payloadBits <= version.dataBitsOf(ecc);
}

/// Returns the bits of all the words of a code, each as 0 or 1.
///
/// Make sure that the [segment] fits in the code.
List<int> compactBitsOf(Segment segment, CompactVersion version, ErrorCorrection? ecc) {
  final data = _dataWordsOf(segment, version, ecc);
  final (:correctionWords, :count) = version.levels[ecc]!;
  final rs = Rs(eccWords: correctionWords);
  final blocks = blockLengthsOf(data.length, count: count);
  final parts = <Uint8List>[];
  for (var i = 0, start = 0; i < count; start += blocks[i++]) {
    parts.add(data.sublist(start, start + blocks[i]));
  }
  final dataBits = version.dataBitsOf(ecc);
  return [
    // In M1 and M3, the last word has only its first 4 bits in the code.
    ..._bitsOf(interleaveBytes(parts)).take(dataBits),
    ..._bitsOf(interleaveBytes([for (final part in parts) rs.encode(part)])),
  ];
}

/// Returns the number of words with data in each block. The last blocks can have one word more.
List<int> blockLengthsOf(int dataWords, {required int count}) => [
  for (var i = 0; i < count; i++) dataWords ~/ count + (i < count - dataWords % count ? 0 : 1),
];

Iterable<int> _bitsOf(Uint8List words) =>
    words.expand((word) => [for (var bit = 7; bit >= 0; bit--) (word >> bit) & 1]);

/// Returns the words with the header, the terminator and the padding.
Uint8List _dataWordsOf(Segment segment, CompactVersion version, ErrorCorrection? ecc) {
  final CompactVersion(:modeBits, :terminatorBits) = version;
  final countBits = version.countBitsOf(segment.type)!;
  final words = Uint8List(version.dataWordsOf(ecc));
  Segment.writeBits(words, at: 0, value: version.modeOf(segment.type), length: modeBits);
  Segment.writeBits(words, at: modeBits, value: segment.values.length, length: countBits);
  segment.writeValues(words, at: modeBits + countBits);
  final capacity = version.dataBitsOf(ecc);
  final bits = modeBits + countBits + segment.payloadBits;
  final end = (math.min(bits + terminatorBits, capacity) + 7) ~/ 8;
  // A last word with 4 bits stays 0.
  for (var i = end; i < capacity ~/ 8; i++) {
    words[i] = (i - end).isEven ? 0xEC : 0x11;
  }
  return words;
}
