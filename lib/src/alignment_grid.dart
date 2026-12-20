import 'dart:math' as math;

import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/image_point.dart';
import 'package:pure_qr/src/info.dart';
import 'package:pure_qr/src/perspective.dart';

/// The search goes this number of steps in each direction from the estimate. A step is a part of a module.
const _searchSteps = 10;
const _stepsPerModule = 4;

/// The smallest number of the 25 modules of an alignment pattern that must have the correct color.
const _minMatches = 21;

/// The positions of the alignment patterns of a code.
///
/// The patterns are on a grid: there is one at each crossing of two `lines`, which are distances from the edge of the
/// code in modules. The element `nodes[row][column]` is the position of a crossing in the image.
typedef AlignmentGrid = ({List<double> lines, List<List<ImagePoint>> nodes});

/// The change of the position in the image for one module to the right, and for one module down.
typedef _Steps = ({ImagePoint right, ImagePoint down});

/// A crossing of the grid.
typedef _Node = ({int row, int column});

/// Finds the alignment patterns of a code of [size] modules.
///
/// The [transform] moves a position in the code to the image. It is correct near the finder patterns, but paper is not
/// flat, so it can be wrong by some modules in other areas. Thus the search starts at the finder patterns, and the
/// error of each pattern improves the estimate for the next patterns.
AlignmentGrid findAlignmentGrid(Bitmap bitmap, Perspective transform, {required int size}) {
  final lines = [for (final line in QrInfo.alignmentPatterns(version: (size - 17) ~/ 4)) line + 0.5];
  final nodes = [
    for (final y in lines) [for (final x in lines) project(transform, (x: x, y: y))],
  ];
  final errors = <_Node, ImagePoint>{};
  for (final node in _fromFinders(lines.length)) {
    final (:row, :column) = node;
    final estimate = _averageNear(node, errors);
    final error = _isFinder(node, lines.length)
        ? estimate
        : _findPattern(bitmap, transform, module: (x: lines[column], y: lines[row]), error: estimate);
    errors[node] = error;
    nodes[row][column] = _move(nodes[row][column], error);
  }
  return (lines: lines, nodes: nodes);
}

/// Returns the nodes of a grid with [count] lines in each direction. The nodes near a finder pattern come first.
List<_Node> _fromFinders(int count) {
  final nodes = [
    for (var row = 0; row < count; row++)
      for (var column = 0; column < count; column++) (row: row, column: column),
  ];
  return nodes..sort((a, b) => _stepsToFinder(a, count).compareTo(_stepsToFinder(b, count)));
}

int _stepsToFinder(_Node node, int count) {
  final (:row, :column) = node;
  final last = count - 1;
  return [row + column, row + last - column, last - row + column].reduce(math.min);
}

/// Returns `true` for the three corners of the grid, which have a finder pattern and no alignment pattern.
bool _isFinder(_Node node, int count) => _stepsToFinder(node, count) == 0;

/// Returns the average of the [errors] of the nodes around [node].
ImagePoint _averageNear(_Node node, Map<_Node, ImagePoint> errors) {
  final near = [
    for (var row = node.row - 1; row <= node.row + 1; row++)
      for (var column = node.column - 1; column <= node.column + 1; column++) ?errors[(row: row, column: column)],
  ];
  return near.isEmpty ? (x: 0, y: 0) : _average(near);
}

/// Returns the error of [transform] at the pattern with the center [module]. If there is no pattern, returns [error].
ImagePoint _findPattern(Bitmap bitmap, Perspective transform, {required ImagePoint module, required ImagePoint error}) {
  final center = project(transform, module);
  final steps = (
    right: _minus(project(transform, (x: module.x + 1, y: module.y)), center),
    down: _minus(project(transform, (x: module.x, y: module.y + 1)), center),
  );
  var most = _minMatches;
  var best = <ImagePoint>[];
  for (var v = -_searchSteps; v <= _searchSteps; v++) {
    for (var u = -_searchSteps; u <= _searchSteps; u++) {
      final candidate = _along(steps, error, u: u / _stepsPerModule, v: v / _stepsPerModule);
      final matches = _countMatches(bitmap, steps, _move(center, candidate));
      if (matches < most) continue;
      if (matches > most) best = [];
      most = matches;
      best.add(candidate);
    }
  }
  return best.isEmpty ? error : _average(best);
}

/// Returns the number of modules around [center] that have the color of an alignment pattern.
int _countMatches(Bitmap bitmap, _Steps steps, ImagePoint center) {
  var matches = 0;
  for (var v = -2; v <= 2; v++) {
    for (var u = -2; u <= 2; u++) {
      final point = _along(steps, center, u: u.toDouble(), v: v.toDouble());
      final (x, y) = (point.x.toInt(), point.y.toInt());
      final isDark = math.max(u.abs(), v.abs()) != 1;
      if (bitmap.isInside(x: x, y: y) && bitmap.get(x: x, y: y) == isDark) matches++;
    }
  }
  return matches;
}

/// Returns the position [u] modules to the right of [start] and [v] modules below it.
ImagePoint _along(_Steps steps, ImagePoint start, {required double u, required double v}) {
  final (:right, :down) = steps;
  return (x: start.x + u * right.x + v * down.x, y: start.y + u * right.y + v * down.y);
}

ImagePoint _move(ImagePoint point, ImagePoint by) => (x: point.x + by.x, y: point.y + by.y);

ImagePoint _minus(ImagePoint a, ImagePoint b) => (x: a.x - b.x, y: a.y - b.y);

ImagePoint _average(List<ImagePoint> points) {
  final sum = points.reduce(_move);
  return (x: sum.x / points.length, y: sum.y / points.length);
}
