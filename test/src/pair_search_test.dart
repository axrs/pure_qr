import 'package:pure_qr/src/pair_search.dart';
import 'package:pure_qr/src/pattern.dart';
import 'package:test/test.dart';

Pattern _patternAt(double x, double y, {double moduleSize = 1, int count = 3}) =>
    Pattern(x: x, y: y, moduleSize: moduleSize, count: count);

/// Returns the position of the guess for each code, from left to right.
List<(int, double, double)> _guessesOf(List<Pattern> patterns) => [
  for (final (:points, :missing) in searchPairs(patterns, isFree: (_) => true))
    switch (missing) {
      0 => (0, points.$1.x, points.$1.y),
      1 => (1, points.$2.x, points.$2.y),
      _ => (3, points.$3.x, points.$3.y),
    },
];

void main() {
  test('two patterns can be a side or the diagonal of a code, on each side of the line', () {
    final guesses = _guessesOf([_patternAt(20, 20), _patternAt(40, 20)]);

    expect(guesses, unorderedEquals([(3, 20, 40), (1, 20, 0), (0, 30, 30), (3, 40, 0), (1, 40, 40), (0, 30, 10)]));
  });

  test('patterns with different sizes are not a pair', () {
    expect(_guessesOf([_patternAt(20, 20), _patternAt(40, 20, moduleSize: 1.5)]), isEmpty);
  });

  test('a pattern in only one row of the image is not in a pair', () {
    expect(_guessesOf([_patternAt(20, 20), _patternAt(40, 20, count: 1)]), isEmpty);
  });

  test('a pattern of a code that the caller found is not in a pair', () {
    final pairs = searchPairs([_patternAt(20, 20), _patternAt(40, 20)], isFree: (pattern) => pattern.x < 30);

    expect(pairs, isEmpty);
  });
}
