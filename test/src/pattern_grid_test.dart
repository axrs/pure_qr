import 'dart:math' as math;

import 'package:pure_qr/src/pattern.dart';
import 'package:pure_qr/src/pattern_grid.dart';
import 'package:test/test.dart';

List<Pattern> _randomPatterns(int count, {int seed = 1}) {
  final random = math.Random(seed);
  return [
    for (var i = 0; i < count; i++)
      Pattern(x: random.nextDouble() * 900, y: random.nextDouble() * 500, moduleSize: 3, count: 1),
  ];
}

void main() {
  test('the rings around a point have each pattern one time', () {
    final patterns = _randomPatterns(300);
    final grid = PatternGrid(patterns);

    final seen = [for (final ring in grid.ringsAround(450, 250)) ...ring.patterns];

    expect(seen, unorderedEquals(patterns));
  });

  test('a pattern of a later ring is not nearer than the reach of an earlier ring', () {
    final patterns = _randomPatterns(300, seed: 2);
    final grid = PatternGrid(patterns);
    const x = 120.0;
    const y = 400.0;

    var reach = 0.0;
    for (final ring in grid.ringsAround(x, y)) {
      for (final pattern in ring.patterns) {
        expect(math.sqrt(math.pow(pattern.x - x, 2) + math.pow(pattern.y - y, 2)), greaterThanOrEqualTo(reach));
      }
      reach = ring.reach;
    }
  });

  test('a point outside the patterns still gets all the patterns', () {
    final patterns = _randomPatterns(50, seed: 3);

    final seen = [for (final ring in PatternGrid(patterns).ringsAround(-400, 2000)) ...ring.patterns];

    expect(seen, unorderedEquals(patterns));
  });

  test('a grid with no patterns has no patterns near a point', () {
    final seen = [for (final ring in PatternGrid([]).ringsAround(10, 10)) ...ring.patterns];

    expect(seen, isEmpty);
  });
}
