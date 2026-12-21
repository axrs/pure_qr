import 'dart:math' as math;

import 'package:pure_qr/src/pattern.dart';

/// The patterns of one ring of cells, and the shortest distance from the center to a pattern of a later ring.
typedef PatternRing = ({List<Pattern> patterns, double reach});

/// The patterns of an image in a grid of square cells. The grid finds the patterns near a point without a check of all
/// the patterns.
final class PatternGrid {
  /// Puts each of [patterns] into the cell that has its center. A cell has approximately one pattern.
  factory PatternGrid(List<Pattern> patterns) {
    if (patterns.isEmpty) return PatternGrid._(const [], columns: 0, rows: 0, cellSize: 1, left: 0, top: 0);
    final left = patterns.map((pattern) => pattern.x).reduce(math.min);
    final top = patterns.map((pattern) => pattern.y).reduce(math.min);
    final width = patterns.map((pattern) => pattern.x).reduce(math.max) - left;
    final height = patterns.map((pattern) => pattern.y).reduce(math.max) - top;
    final cellSize = math.max(1.0, math.sqrt(width * height / patterns.length));
    final columns = width ~/ cellSize + 1;
    final rows = height ~/ cellSize + 1;
    final cells = List.generate(columns * rows, (_) => <Pattern>[]);
    for (final pattern in patterns) {
      final column = (pattern.x - left) ~/ cellSize;
      final row = (pattern.y - top) ~/ cellSize;
      cells[row * columns + column].add(pattern);
    }
    return PatternGrid._(cells, columns: columns, rows: rows, cellSize: cellSize, left: left, top: top);
  }

  PatternGrid._(
    this._cells, {
    required this._columns,
    required this._rows,
    required this._cellSize,
    required this._left,
    required this._top,
  });

  final List<List<Pattern>> _cells;
  final int _columns;
  final int _rows;
  final double _cellSize;
  final double _left;
  final double _top;

  /// Returns the patterns of each ring of cells around the point ([x], [y]), from the nearest ring to the farthest.
  ///
  /// The first ring is the cell of the point. Each next ring is one cell wider on each side. A pattern of a later ring
  /// is at least `reach` from the point.
  Iterable<PatternRing> ringsAround(double x, double y) sync* {
    final column = _indexOf(x - _left, _columns);
    final row = _indexOf(y - _top, _rows);
    final lastRing = [column, _columns - 1 - column, row, _rows - 1 - row].reduce(math.max);
    for (var ring = 0; ring <= lastRing; ring++) {
      yield (patterns: _ring(column, row, ring), reach: ring * _cellSize);
    }
  }

  int _indexOf(double offset, int count) => math.max(0, math.min(count - 1, offset ~/ _cellSize));

  List<Pattern> _ring(int column, int row, int ring) {
    final patterns = <Pattern>[];
    for (var y = row - ring; y <= row + ring; y++) {
      if (y < 0 || y >= _rows) continue;
      final isEdge = y == row - ring || y == row + ring;
      final step = isEdge ? 1 : math.max(1, 2 * ring);
      for (var x = column - ring; x <= column + ring; x += step) {
        if (x >= 0 && x < _columns) patterns.addAll(_cells[y * _columns + x]);
      }
    }
    return patterns;
  }
}
