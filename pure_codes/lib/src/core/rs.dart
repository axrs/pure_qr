import 'dart:typed_data';

import 'package:pure_codes/src/core/gf.dart';

/// Reed-Solomon encoder over GF(2^8)
/// (ISO/IEC 18004:2024 §7.5.2 / Annex B).
class Rs {
  /// Creates a Reed-Solomon codec producing [eccWords] error correction
  /// codewords per block.
  const Rs({required this.eccWords});

  /// Number of error correction codewords per block.
  final int eccWords;

  /// Returns the [eccWords] error correction codewords for the data
  /// block [from].
  Uint8List encode(Uint8List from) => _remainderOf(from, length: from.length);

  /// Returns the remainder of the first [length] words of [data], divided by the generator polynomial.
  ///
  /// The variables have the 32 bytes of the remainder, so each step changes 4 bytes at the same time. The loop is written
  /// out, because it is then two times faster than with a list.
  Uint8List _remainderOf(Uint8List data, {required int length}) {
    if (eccWords > _tableWords * 4) return _longRemainderOf(data, length: length);
    final table = _tables[eccWords] ??= _createTable(eccWords);
    var (w0, w1, w2, w3, w4, w5, w6, w7) = (0, 0, 0, 0, 0, 0, 0, 0);
    for (var i = 0; i < length; i++) {
      final entry = ((w0 >> 24) ^ data[i]) * _tableWords;
      w0 = (w0 << 8 & 0xFFFFFFFF | w1 >> 24) ^ table[entry];
      w1 = (w1 << 8 & 0xFFFFFFFF | w2 >> 24) ^ table[entry + 1];
      w2 = (w2 << 8 & 0xFFFFFFFF | w3 >> 24) ^ table[entry + 2];
      w3 = (w3 << 8 & 0xFFFFFFFF | w4 >> 24) ^ table[entry + 3];
      w4 = (w4 << 8 & 0xFFFFFFFF | w5 >> 24) ^ table[entry + 4];
      w5 = (w5 << 8 & 0xFFFFFFFF | w6 >> 24) ^ table[entry + 5];
      w6 = (w6 << 8 & 0xFFFFFFFF | w7 >> 24) ^ table[entry + 6];
      w7 = (w7 << 8 & 0xFFFFFFFF) ^ table[entry + 7];
    }
    final words = [w0, w1, w2, w3, w4, w5, w6, w7];
    return .fromList([for (var i = 0; i < eccWords; i++) (words[i >> 2] >> (24 - 8 * (i & 3))) & 0xFF]);
  }

  /// Does the same as [_remainderOf] for a remainder that does not fit in the tables.
  Uint8List _longRemainderOf(Uint8List data, {required int length}) => .fromList(
    Gf.remainderPoly([...data.take(length), ...Uint8List(eccWords)], Gf.divisorPoly(degree: eccWords)),
  );

  /// For each number of error correction codewords, the products of each byte and the generator polynomial.
  static final Map<int, Uint32List> _tables = {};

  /// The number of 32-bit words of one product. A longer remainder uses no table.
  static const _tableWords = 8;

  static Uint32List _createTable(int eccWords) {
    // The first coefficient is always 1. Its product goes out of the remainder.
    final divisor = Gf.divisorPoly(degree: eccWords).sublist(1);
    final table = Uint32List(256 * _tableWords);
    for (var value = 1; value < 256; value++) {
      for (var i = 0; i < eccWords; i++) {
        table[value * _tableWords + (i >> 2)] |= Gf.mul(x: divisor[i], y: value) << (24 - 8 * (i & 3));
      }
    }
    return table;
  }
}
