import 'dart:typed_data';

import 'package:pure_qr/src/debug.dart';
import 'package:pure_qr/src/gf.dart';
import 'package:pure_qr/src/gf_tables.dart';

/// Reed-Solomon encoder/decoder over GF(2^8)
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

  /// Does the same as [_remainderOf] for a remainder that is larger than the remainder of a QR code.
  Uint8List _longRemainderOf(Uint8List data, {required int length}) => .fromList(
    Gf.remainderPoly([...data.take(length), ...Uint8List(eccWords)], Gf.divisorPoly(degree: eccWords)),
  );

  /// For each number of error correction codewords, the products of each byte and the generator polynomial.
  static final Map<int, Uint32List> _tables = {};

  /// The number of 32-bit words of one product. A block of a QR code has a maximum of 30 error correction codewords.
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

  /// Corrects errors in the codeword block [to] (data followed by error
  /// correction bytes) and returns the corrected copy.
  ///
  /// Returns `null` if there are more errors than the code can correct.
  Uint8List? decode(Uint8List to) {
    qrLog(() => 'Rs.decode(eccWords: $eccWords, length: ${to.length})');
    final corrected = Uint8List.fromList(to);
    final difference = _differenceOf(to);
    if (difference.every((value) => value == 0)) return corrected;
    final syndrome = _syndromeOf(difference);

    final polynomials = Gf.euclidian(Gf.monomial(eccWords, 1), Gf.polynomial(syndrome), eccWords);
    if (polynomials == null) return null;
    final [locator, evaluator] = polynomials;
    final locations = _locate(locator);
    if (locations == null) return null;
    qrLog(() => 'Rs.decode: correcting ${locations.length} errors');
    for (final location in locations) {
      final position = corrected.length - 1 - Gf.log(x: location);
      if (position < 0) return null;
      corrected[position] ^= _errorAt(location, locations, evaluator);
    }
    return corrected;
  }

  /// Returns the remainder of [block], divided by the generator polynomial. It has only zeros if the block has no errors.
  ///
  /// This is the difference between the error correction words of the block, and the correct words for its data.
  Uint8List _differenceOf(Uint8List block) {
    final length = block.length - eccWords;
    if (length < 0) return block;
    final difference = _remainderOf(block, length: length);
    for (var i = 0; i < eccWords; i++) {
      difference[i] ^= block[length + i];
    }
    return difference;
  }

  /// Returns the values of a block at the powers of 2, from the highest power to the lowest.
  ///
  /// The generator polynomial is 0 at these powers. Thus the block and its [remainder] have the same values there.
  List<int> _syndromeOf(Uint8List remainder) => [
    for (var power = eccWords - 1; power >= 0; power--) _valueAt(power, remainder),
  ];

  /// Returns the value of the polynomial [block] at `2^power`.
  ///
  /// This is the same as `Gf.evalPoly`. But it reads the logarithms directly, because a decode calls it for each word
  /// of the remainder and each power.
  static int _valueAt(int power, Uint8List block) {
    final exp = kGfExp;
    final log = kGfLog;
    var value = 0;
    for (var i = 0; i < block.length; i++) {
      value = value == 0 ? block[i] : exp[log[value] + power] ^ block[i];
    }
    return value;
  }

  /// Returns the location of each error: the inverses of the roots of [locator]. Returns `null` if the number of roots
  /// is not the degree of [locator].
  static List<int>? _locate(List<int> locator) {
    final count = Gf.degree(locator);
    final roots = Iterable.generate(255, (i) => i + 1).where((value) => Gf.evalPoly(locator, value) == 0);
    final locations = [for (final root in roots.take(count)) Gf.inv(x: root)];
    return locations.length == count ? locations : null;
  }

  /// Returns the difference between the wrong value and the correct value at [location], with the algorithm of Forney.
  static int _errorAt(int location, List<int> locations, List<int> evaluator) {
    final inverse = Gf.inv(x: location);
    final denominator = locations
        .where((other) => other != location)
        .fold(
          1,
          (product, other) => Gf.mul(
            x: product,
            y: 1 ^ Gf.mul(x: other, y: inverse),
          ),
        );
    return Gf.mul(
      x: Gf.evalPoly(evaluator, inverse),
      y: Gf.inv(x: denominator),
    );
  }
}
