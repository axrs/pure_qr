import 'dart:math' as math;

import 'package:pure_codes/src/core/gray_view.dart';
import 'package:pure_codes/src/core/image_point.dart';
import 'package:pure_codes/src/core/module_map.dart';

/// The distances by which the fitter moves a corner, in modules.
const _steps = [0.4, 0.2, 0.1, 0.05];

/// The largest distance between a corner and its first position, in modules.
///
/// Without a limit, a grid with a wrong size can also be clear, if the data has a pattern.
const _maxShift = 1.2;

/// The part of the score that a map loses for each module of distance from the first position.
const _tension = 0.05;

/// The importance of two modules whose colors are known, in comparison with two modules of the data.
const _knownWeight = 3.0;

/// Two modules that are next to each other. The position is the center of the first one, and the second one is at the
/// distance (`dx`, `dy`) from it.
///
/// The `sign` is 1 if the first module is darker, and -1 if it is lighter. It is 0 if the colors are equal or not known.
typedef ModulePair = ({double x, double y, double dx, double dy, int sign});

/// Returns the sign of a pair whose modules have the colors [first] and [second], with `true` for dark.
int signOfColors(bool? first, bool? second) {
  if (first == null || second == null || first == second) return 0;
  return first ? 1 : -1;
}

/// Moves the corners of [start] until the difference between the modules of the [pairs] is as large as possible.
ModuleMap fitMap(ModuleMap start, GrayView gray, List<ModulePair> pairs) {
  var best = start;
  final clarity = _scoreOf(start, gray, pairs);
  var bestScore = clarity;
  for (final step in _steps) {
    for (var i = 0, failures = 0; failures < 16; i++) {
      final moved = _move(best, i % 16, distance: step * start.moduleSide);
      final distances = [for (var k = 0; k < 4; k++) distanceBetween(moved.corners[k], start.corners[k])];
      final shift = distances.reduce(math.max) / start.moduleSide;
      failures++;
      if (shift > _maxShift) continue;
      final score = _scoreOf(moved, gray, pairs) - _tension * shift * clarity;
      if (score > bestScore) (best, bestScore, failures) = (moved, score, 0);
    }
  }
  return best;
}

/// Moves one corner of [map] in one of the 16 ways: 4 corners, 2 axes and 2 signs.
ModuleMap _move(ModuleMap map, int way, {required double distance}) {
  final signed = way.isEven ? distance : -distance;
  final (dx, dy) = (way ~/ 2).isEven ? (signed, 0.0) : (0.0, signed);
  final (:x, :y) = map.corners[way ~/ 4];
  return ModuleMap(corners: [...map.corners]..[way ~/ 4] = (x: x + dx, y: y + dy), modules: map.modules);
}

double _scoreOf(ModuleMap map, GrayView gray, List<ModulePair> pairs) {
  var sum = 0.0;
  for (final (:x, :y, :dx, :dy, :sign) in pairs) {
    final first = map.brightnessAt(gray, x, y);
    final second = map.brightnessAt(gray, x + dx, y + dy);
    final difference = second - first;
    sum += sign == 0 ? difference.abs() : _knownWeight * sign * difference;
  }
  return sum;
}
