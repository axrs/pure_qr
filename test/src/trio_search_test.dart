import 'dart:math' as math;

import 'package:pure_qr/src/pattern.dart';
import 'package:pure_qr/src/trio_search.dart';
import 'package:test/test.dart';

Pattern _patternAt(double x, double y, {double moduleSize = 2}) =>
    Pattern(x: x, y: y, moduleSize: moduleSize, count: 3);

/// Returns the patterns at the corner and at the ends of two arms of 100 pixels, with [degrees] between the arms.
List<Pattern> _cornerOf(double degrees) {
  final angle = degrees * math.pi / 180;
  return [_patternAt(0, 0), _patternAt(100, 0), _patternAt(100 * math.cos(angle), 100 * math.sin(angle))];
}

/// Returns the top left pattern of each trio.
List<Pattern> _topLeftsOf(List<Pattern> patterns) => [
  for (final trio in searchTrios(patterns, isFree: (_) => true)) trio.$1,
];

void main() {
  test('a corner with a right angle is the top left pattern of the first trio', () {
    final patterns = _cornerOf(90);

    expect(_topLeftsOf(patterns).first, same(patterns.first));
  });

  test('a corner of 40 degrees can be the top left pattern, as in a code that the camera sees from the side', () {
    final patterns = _cornerOf(40);

    expect(_topLeftsOf(patterns), contains(same(patterns.first)));
  });

  test('a corner of 30 degrees is not the top left pattern', () {
    final patterns = _cornerOf(30);

    expect(_topLeftsOf(patterns), isNot(contains(same(patterns.first))));
  });

  test('the photo of a code from the side gives the trio with the correct top left pattern', () {
    // The centers of the patterns in perspective/image032.jpg of BoofCV. The first pattern is the top left one.
    final patterns = [
      _patternAt(517, 278, moduleSize: 2.5),
      _patternAt(542, 390, moduleSize: 2.8),
      _patternAt(489, 332, moduleSize: 1.9),
    ];

    final trios = searchTrios(patterns, isFree: (_) => true).toList();

    expect(trios.map((trio) => trio.$1), contains(same(patterns.first)));
  });

  group('withoutNoise', () {
    List<Pattern> patterns(int count) => [
      for (var i = 0; i < count; i++) Pattern(x: 20.0 * i, y: 0, moduleSize: 1.4),
      const Pattern(x: 0, y: 90, moduleSize: 4),
    ];

    test('removes many small patterns of one row', () {
      expect(withoutNoise(patterns(40), minModuleSize: 2).single.moduleSize, 4);
      expect(withoutNoise(patterns(40), minModuleSize: 0), hasLength(41));
    });

    test('keeps a small number of small patterns', () {
      expect(withoutNoise(patterns(9), minModuleSize: 2), hasLength(10));
    });
  });
}
