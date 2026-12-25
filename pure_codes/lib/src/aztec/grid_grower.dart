import 'package:pure_codes/src/aztec/aztec_grid.dart';
import 'package:pure_codes/src/aztec/aztec_layout.dart';
import 'package:pure_codes/src/core/gray_view.dart';
import 'package:pure_codes/src/core/map_fitter.dart';

/// The largest number of modules that the grower reads to measure a grid.
const _maxModules = 400;

/// The growth of the square in one step.
const _growth = 1.3;

/// Makes the grid of the center larger in steps, until it has all the modules of [layout].
///
/// An error in the position of the center becomes larger with the distance. Thus the function moves the corners after
/// each step, until the difference between modules next to each other is as large as possible.
AztecGrid growGrid(AztecGrid start, GrayView gray, AztecLayout layout, {required bool isInverted}) {
  final end = layout.size / 2;
  var grid = start;
  while (true) {
    final reach = grid.reach * _growth < end ? grid.reach * _growth : end;
    final pairs = _pairsOf(layout, reach, isInverted: isInverted);
    grid = AztecGrid(fitMap(grid.reaching(reach).map, gray, pairs).corners, reach: reach);
    if (reach == end) return grid;
  }
}

/// Returns the pairs of modules in the square with [reach]. The inner part of the square is correct already.
List<ModulePair> _pairsOf(AztecLayout layout, double reach, {required bool isInverted}) {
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
                signOfColors(layout.patternAt(x, y), isDown ? layout.patternAt(x, y + 1) : layout.patternAt(x + 1, y)) *
                (isInverted ? -1 : 1),
          ),
  ];
}
