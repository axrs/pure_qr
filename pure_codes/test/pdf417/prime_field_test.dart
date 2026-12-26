import 'dart:math' as math;

import 'package:pure_codes/src/pdf417/prime_field.dart';
import 'package:test/test.dart';

void main() {
  final random = math.Random(1);
  final data = [for (var i = 0; i < 60; i++) random.nextInt(929)];

  /// Returns the words with [missing] words that are `null`, and [wrong] words with a different value.
  List<int?> damaged(List<int> words, {required int missing, required int wrong}) {
    final places = [for (var i = 0; i < words.length; i++) i]..shuffle(random);
    final result = <int?>[...words];
    for (final (k, i) in places.take(missing + wrong).indexed) {
      result[i] = k < missing ? null : (words[i] + 1 + random.nextInt(928)) % 929;
    }
    return result;
  }

  test('parityOf gives the words of the example in the standard', () {
    expect(parityOf([5, 453, 178, 121, 239], 4), [452, 327, 657, 619]);
  });

  test('repairWords repairs wrong and missing words up to the limit', () {
    for (final count in [4, 8, 16, 64]) {
      final words = [...data, ...parityOf(data, count)];
      for (var missing = 0; missing <= count - 2; missing++) {
        final broken = damaged(words, missing: missing, wrong: (count - 2 - missing) ~/ 2);
        expect(repairWords(broken, count), words, reason: '$count words, $missing missing');
      }
    }
  });

  test('repairWords gives no words for too much damage', () {
    final words = [...data, ...parityOf(data, 8)];

    expect(repairWords(damaged(words, missing: 7, wrong: 0), 8), isNull);
    expect(repairWords(damaged(words, missing: 0, wrong: 20), 8), isNull);
  });
}
