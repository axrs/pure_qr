import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_codes/src/core/gray_view.dart';
import 'package:pure_codes/src/core/map_fitter.dart';
import 'package:pure_codes/src/core/module_map.dart';
import 'package:pure_codes/src/core/quad.dart';
import 'package:pure_codes/src/core/sharpen.dart';
import 'package:pure_codes/src/core/soft_modules.dart';
import 'package:pure_codes/src/datamatrix/data_matrix_size.dart';

/// The smallest part of the modules of the four sides that must have the correct color.
const _minCorrect = 0.8;

/// The largest number of sizes that agree with one outline.
const _maxSizes = 3;

/// The largest number of modules that the fitter reads, in addition to those of the lines.
const _maxModules = 400;

/// A size of a code, and the position of its modules in the image.
typedef DataMatrixGrid = ({DataMatrixSize size, ModuleMap map});

/// Returns the sizes whose lines agree with the image between the four [corners], with the best first.
List<DataMatrixGrid> matchSizes(Quad corners, GrayView gray, {required bool isInverted}) {
  final matches = [
    for (final size in kSquareSizes.followedBy(kRectangleSizes))
      if (_mapOf(size, corners) case final map when map.moduleSide >= 1)
        (grid: (size: size, map: map), score: _scoreOf(size, map, gray, isInverted: isInverted)),
  ].where((match) => match.score >= _minCorrect).toList()..sort((a, b) => b.score.compareTo(a.score));
  return [for (final match in matches.take(_maxSizes)) match.grid];
}

ModuleMap _mapOf(DataMatrixSize size, Quad corners) {
  final (width, height) = (size.columns.toDouble(), size.rows.toDouble());
  return ModuleMap(
    corners: corners,
    modules: [(x: 0, y: 0), (x: width, y: 0), (x: width, y: height), (x: 0, y: height)],
  );
}

/// Returns the part of the modules of the top line and of the right line that have the correct color.
///
/// The solid lines are known already, so their brightness gives the brightness of a dark module.
double _scoreOf(DataMatrixSize size, ModuleMap map, GrayView gray, {required bool isInverted}) {
  final DataMatrixSize(:rows, :columns) = size;
  final sign = isInverted ? -1 : 1;
  double read(int x, int y) => sign * map.brightnessAt(gray, x + 0.5, y + 0.5);
  final top = [for (var x = 0; x < columns; x++) read(x, 0)];
  final right = [for (var y = 0; y < rows; y++) read(columns - 1, y)];
  // A dark module is darker than the modules next to it.
  var correct = 0;
  for (final (line, first) in [(top, 0), (right, 1)]) {
    for (var i = 1; i < line.length; i++) {
      final isDark = i % 2 == first;
      if (isDark ? line[i] < line[i - 1] - 2 : line[i] > line[i - 1] + 2) correct++;
    }
  }
  return correct / (rows + columns - 2);
}

/// Moves the corners of [grid] until the modules are clear.
DataMatrixGrid fitGrid(DataMatrixGrid grid, GrayView gray, {required bool isInverted}) {
  final size = grid.size;
  final step = math.max(1, (size.rows * size.columns / _maxModules).ceil());
  final sign = isInverted ? -1 : 1;
  final pairs = <ModulePair>[
    for (var y = 0; y < size.rows - 1; y++)
      for (var x = 0; x < size.columns - 1; x++)
        if ((y * size.columns + x) % step == 0 || size.patternAt(x, y) != null)
          for (final (dx, dy) in const [(1, 0), (0, 1)])
            (
              x: x + 0.5,
              y: y + 0.5,
              dx: dx.toDouble(),
              dy: dy.toDouble(),
              sign: sign * signOfColors(size.patternAt(x, y), size.patternAt(x + dx, y + dy)),
            ),
  ];
  return (size: size, map: fitMap(grid.map, gray, pairs));
}

/// Returns the words of the code, first from the modules as they are, and then with more contrast between them.
Iterable<List<int>> readWords(DataMatrixGrid grid, GrayView gray, {required bool isInverted}) sync* {
  final (:size, :map) = grid;
  // The classes for the colors need a square. For a rectangle, repeat the rows.
  final side = math.max(size.rows, size.columns);
  final rows = [
    for (var y = 0; y < size.rows; y++) [for (var x = 0; x < side; x++) map.averageAt(gray, x + 0.5, y + 0.5)],
  ];
  final values = Float32List.fromList([for (var y = 0; y < side; y++) ...rows[y % size.rows]]);
  for (final read in [() => values, () => sharpen(values, size: side)]) {
    final colors = SoftModules.of(read(), size: side, isInverted: isInverted).colors;
    final words = List.filled(size.dataWords + size.parityWords, 0);
    for (final (i, position) in size.positions.indexed) {
      final isDark = colors[position ~/ size.columns * side + position % size.columns] > 0;
      words[i ~/ 8] = words[i ~/ 8] << 1 | (isDark ? 1 : 0);
    }
    yield words;
  }
}
