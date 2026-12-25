import 'dart:typed_data';

import 'package:pure_codes/src/core/word_field_repair.dart';

/// The arithmetic of a Galois field with words of 4 to 12 bits, and Reed-Solomon codes with these words.
///
/// The first root of the generator polynomial is 2, as in an Aztec code. In a QR code and a Ring Code it is 1.
final class WordField {
  /// Creates the field with words of [bits] bits, from a primitive [polynomial].
  factory WordField(int bits, {required int polynomial}) {
    final order = (1 << bits) - 1;
    final powers = Uint16List(2 * order);
    final logs = Uint16List(order + 1);
    var power = 1;
    for (var i = 0; i < order; i++) {
      powers[i] = powers[i + order] = power;
      logs[power] = i;
      power <<= 1;
      if (power > order) power ^= polynomial;
    }
    return ._(order, powers, logs);
  }

  const WordField._(this.order, this._powers, this._logs);

  /// The number of words that are not 0.
  final int order;

  final Uint16List _powers;
  final Uint16List _logs;

  /// Returns 2 to the power of [exponent], which is not negative.
  int power(int exponent) => _powers[exponent % order];

  /// Returns the product of [a] and [b].
  int multiply(int a, int b) => a == 0 || b == 0 ? 0 : _powers[_logs[a] + _logs[b]];

  /// Returns [a] divided by [b], which is not 0.
  int divide(int a, int b) => a == 0 ? 0 : _powers[_logs[a] + order - _logs[b]];

  /// Returns [data], and then [parity] words that can repair it.
  List<int> addParity(List<int> data, int parity) {
    final generator = _generatorOf(parity);
    final rest = List.filled(parity, 0);
    for (final word in data) {
      final factor = word ^ rest.first;
      for (var i = 0; i < parity; i++) {
        rest[i] = (i + 1 < parity ? rest[i + 1] : 0) ^ multiply(factor, generator[i + 1]);
      }
    }
    return [...data, ...rest];
  }

  /// Returns the product of `(x - 2^i)` for each `i` from 1 to [degree]. The highest degree is first.
  List<int> _generatorOf(int degree) {
    var product = [1];
    for (var i = 1; i <= degree; i++) {
      final root = power(i);
      product = [
        for (var k = 0; k <= product.length; k++)
          (k < product.length ? product[k] : 0) ^ (k > 0 ? multiply(product[k - 1], root) : 0),
      ];
    }
    return product;
  }

  /// Repairs [words], whose last [parity] words come from [addParity]. Returns `null` if they have too much damage.
  List<int>? repair(List<int> words, int parity) => repairWords(this, words, parity: parity);
}
