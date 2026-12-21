import 'dart:math' as math;

import 'package:pure_qr/src/pattern.dart';
import 'package:pure_qr/src/run_scanner.dart';
import 'package:test/test.dart';

void main() {
  test('PatternMerger gives the same patterns as mergePattern', () {
    final random = math.Random(5);
    final centers = [for (var i = 0; i < 60; i++) (random.nextDouble() * 400, random.nextDouble() * 400)];
    final candidates = [
      for (var i = 0; i < 2000; i++)
        if (centers[random.nextInt(centers.length)] case (final x, final y))
          Pattern(
            x: x + random.nextDouble() * 6 - 3,
            y: y + random.nextDouble() * 6 - 3,
            moduleSize: 2 + random.nextDouble() * 4,
            count: 1,
          ),
    ];

    final expected = <Pattern>[];
    for (final candidate in candidates) {
      mergePattern(expected, candidate);
    }
    final actual = <Pattern>[];
    final merger = PatternMerger(actual);
    candidates.forEach(merger.merge);

    expect(actual, hasLength(expected.length));
    for (final (index, pattern) in actual.indexed) {
      final other = expected[index];
      expect(
        (pattern.x, pattern.y, pattern.moduleSize, pattern.count),
        (other.x, other.y, other.moduleSize, other.count),
      );
    }
  });
}
