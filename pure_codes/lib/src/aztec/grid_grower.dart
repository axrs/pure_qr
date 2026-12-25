import 'dart:math' as math;

import 'package:pure_codes/src/aztec/aztec_grid.dart';
import 'package:pure_codes/src/aztec/aztec_layout.dart';
import 'package:pure_codes/src/core/gray_view.dart';
import 'package:pure_codes/src/core/image_point.dart';

/// The distances by which the grower moves a corner, in modules.
const _steps = [0.4, 0.2, 0.1, 0.05];

/// The largest distance between a corner and its first position, in modules.
///
/// Without a limit, a grid with a wrong size can also be clear, if the data has a pattern.
const _maxShift = 1.2;

/// The part of the score that a grid loses for each module of distance from the first position.
const _tension = 0.05;

/// The importance of two modules whose colors are known, in comparison with two modules of the data.
const _knownWeight = 3.0;

/// The largest number of modules that the grower reads to measure a grid.
const _maxModules = 400;

/// The growth of the square in one step.
const _growth = 1.3;

/// Two modules, the second one to the right of the first one or below it. The `sign` is 0 if the colors are not known.
///
/// It is 1 if the first module is darker, and -1 if it is lighter.
typedef _Pair = ({double x, double y, bool isDown, int sign});

/// Makes the grid of the center larger in steps, until it has all the modules of [layout].
///
/// An error in the position of the center becomes larger with the distance. Thus the function moves the corners after
/// each step, until the difference between modules next to each other is as large as possible.
AztecGrid growGrid(AztecGrid start, GrayView gray, AztecLayout layout, {required bool isInverted}) {
  final end = layout.size / 2;
  var grid = start;
  while (true) {
    final reach = grid.reach * _growth < end ? grid.reach * _growth : end;
    final fitter = _Fitter(gray, _pairsOf(layout, reach, isInverted: isInverted));
    grid = fitter.fit(grid.reaching(reach));
    if (reach == end) return grid;
  }
}

/// Returns the pairs of modules in the square with [reach]. The inner part of the square is correct already.
List<_Pair> _pairsOf(AztecLayout layout, double reach, {required bool isInverted}) {
  final last = (reach - 0.5).floor();
  final modules = [
    for (var y = -last; y < last; y++)
      for (var x = -last; x < last; x++)
        if (last < 8 || x.abs() * 2 > last || y.abs() * 2 > last) (x, y),
  ];
  final step = (modules.length / _maxModules).ceil();
  return [
    for (final (i, (x, y)) in modules.indexed)
      if (i % step == 0 || layout.patternAt(x, y) != null)
        for (final isDown in const [false, true])
          (
            x: x.toDouble(),
            y: y.toDouble(),
            isDown: isDown,
            sign:
                _signOf(layout.patternAt(x, y), isDown ? layout.patternAt(x, y + 1) : layout.patternAt(x + 1, y)) *
                (isInverted ? -1 : 1),
          ),
  ];
}

int _signOf(bool? first, bool? second) {
  if (first == null || second == null || first == second) return 0;
  return first ? 1 : -1;
}

final class _Fitter {
  _Fitter(this._gray, this._pairs);

  final GrayView _gray;
  final List<_Pair> _pairs;

  /// Moves each corner of [start] in each direction while this makes the modules clearer.
  AztecGrid fit(AztecGrid start) {
    var best = start;
    final clarity = _scoreOf(start);
    var bestScore = clarity;
    for (final step in _steps) {
      for (var i = 0, failures = 0; failures < 16; i++) {
        final moved = _move(best, i % 16, distance: step * start.moduleSide);
        final shift =
            [for (var k = 0; k < 4; k++) distanceBetween(moved.corners[k], start.corners[k])].reduce(math.max) /
            start.moduleSide;
        failures++;
        if (shift > _maxShift) continue;
        final score = _scoreOf(moved) - _tension * shift * clarity;
        if (score > bestScore) (best, bestScore, failures) = (moved, score, 0);
      }
    }
    return best;
  }

  /// Moves one corner of [grid] in one of the 16 ways: 4 corners, 2 axes and 2 signs.
  AztecGrid _move(AztecGrid grid, int way, {required double distance}) {
    final signed = way.isEven ? distance : -distance;
    final (dx, dy) = (way ~/ 2).isEven ? (signed, 0.0) : (0.0, signed);
    final (:x, :y) = grid.corners[way ~/ 4];
    return AztecGrid([...grid.corners]..[way ~/ 4] = (x: x + dx, y: y + dy), reach: grid.reach);
  }

  double _scoreOf(AztecGrid grid) {
    var sum = 0.0;
    for (final (:x, :y, :isDown, :sign) in _pairs) {
      final first = grid.brightnessAt(_gray, x, y);
      final second = isDown ? grid.brightnessAt(_gray, x, y + 1) : grid.brightnessAt(_gray, x + 1, y);
      final difference = second - first;
      sum += sign == 0 ? difference.abs() : _knownWeight * sign * difference;
    }
    return sum;
  }
}
