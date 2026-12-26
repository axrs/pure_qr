import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_qr/src/info.dart';

/// A text in one encoding mode. It is ready for the code words of any version.
class Segment {
  const Segment._({required this.type, required this.values, required this.payloadBits});

  /// Encodes [text] in the mode [type]. The function [encoder] gives the bytes of [EncodingType.byte].
  ///
  /// Returns `null` if the mode does not have a character of [text], or if the package cannot encode the mode.
  static Segment? encode(String text, {required EncodingType type, required Uint8List Function(String) encoder}) {
    switch (type) {
      case .numeric:
        final values = QrInfo.decodeAlphabet(alphabet: QrInfo.numericAlphabet, input: text);
        if (values == null) return null;
        final bits = values.length ~/ 3 * 10 + const [0, 4, 7][values.length % 3];
        return Segment._(type: type, values: values, payloadBits: bits);
      case .alphanumeric:
        final values = QrInfo.decodeAlphabet(alphabet: QrInfo.alphanumericAlphabet, input: text);
        if (values == null) return null;
        return Segment._(type: type, values: values, payloadBits: values.length * 11 ~/ 2 + values.length % 2);
      case .byte:
        final values = encoder(text);
        return Segment._(type: type, values: values, payloadBits: values.length * 8);
      case .kanji || .eci:
        return null;
    }
  }

  /// The encoding mode.
  final EncodingType type;

  /// The digits, the indexes in the alphanumeric alphabet, or the bytes.
  final List<int> values;

  /// The number of bits that [values] use.
  final int payloadBits;

  /// Returns the number of bits with the header of [version].
  int bitLength({required int version}) => 4 + QrInfo.lengthBits(version: version, type: type) + payloadBits;

  /// Returns `true` if a code of [version] and [ecc] has sufficient capacity.
  bool fits({required int version, required ErrorCorrection ecc}) =>
      bitLength(version: version) <= QrInfo.capacity(version: version, ecc: ecc).capacity;

  /// Returns the data code words for [version] and [ecc], with the header, the terminator and the padding.
  ///
  /// Make sure that the segment [fits] in the code.
  Uint8List toDataWords({required int version, required ErrorCorrection ecc}) {
    final capacity = QrInfo.capacity(version: version, ecc: ecc).capacity;
    final bits = bitLength(version: version);

    final words = Uint8List(capacity ~/ 8);
    final mode = int.parse(QrInfo.modeBits[type]!, radix: 2);
    final countBits = QrInfo.lengthBits(version: version, type: type);
    writeBits(words, at: 0, value: mode, length: 4);
    writeBits(words, at: 4, value: values.length, length: countBits);
    writeValues(words, at: 4 + countBits);

    // The terminator is zero, and the buffer already contains zeros.
    final end = (bits + math.min(4, capacity - bits) + 7) ~/ 8;
    for (var i = end; i < words.length; i++) {
      words[i] = (i - end).isEven ? 0xEC : 0x11;
    }
    return words;
  }

  /// Writes the values to [words] from the bit [at].
  void writeValues(Uint8List words, {required int at}) {
    switch (type) {
      case .numeric:
        _writeGroups(words, at: at, base: 10, lengths: const [0, 4, 7, 10]);
      case .alphanumeric:
        _writeGroups(words, at: at, base: 45, lengths: const [0, 6, 11]);
      case .byte || .kanji || .eci:
        _writeGroups(words, at: at, base: 256, lengths: const [0, 8]);
    }
  }

  /// Writes the values in groups. The element `n` of [lengths] is the number of bits of a group of `n` values.
  void _writeGroups(Uint8List words, {required int at, required int base, required List<int> lengths}) {
    final size = lengths.length - 1;
    var position = at;
    for (var i = 0; i < values.length; i += size) {
      final count = math.min(size, values.length - i);
      var group = 0;
      for (var j = 0; j < count; j++) {
        group = group * base + values[i + j];
      }
      writeBits(words, at: position, value: group, length: lengths[count]);
      position += lengths[count];
    }
  }

  /// Writes the last [length] bits of [value] to [words] from the bit [at]. The bits of [words] must be 0.
  static void writeBits(Uint8List words, {required int at, required int value, required int length}) {
    var position = at;
    var left = length;
    while (left > 0) {
      final free = 8 - (position & 7);
      final count = math.min(free, left);
      final part = (value >> (left - count)) & ((1 << count) - 1);
      words[position >> 3] |= part << (free - count);
      position += count;
      left -= count;
    }
  }
}
