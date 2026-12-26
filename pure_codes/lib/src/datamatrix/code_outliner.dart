import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_codes/src/core/bitmap.dart';
import 'package:pure_codes/src/core/image_point.dart';
import 'package:pure_codes/src/core/quad.dart';
import 'package:pure_codes/src/core/region.dart';
import 'package:pure_codes/src/datamatrix/l_finder.dart';

/// The number of cells on the side of a module. The outliner puts the pixels in cells to go over light modules.
const _cellsPerModule = 3;

/// The largest light distance between two dark cells of one code, in modules.
const _maxGap = 1.25;

/// Returns the four sides of the code with [lines], or `null` if its dark modules do not have an outline with 4 sides.
///
/// The modules of the two dotted lines do not touch each other. The function goes from the solid lines to each dark
/// pixel that has a distance of one module or less from a known pixel. The quiet zone is wider than this distance.
Quad? outlineCode(Bitmap bitmap, SolidLines lines, {required bool isDark}) {
  final cells = _Cells.around(bitmap, lines, isDark: isDark);
  final region = cells.regionFrom(lines.corner);
  if (region == null) return null;
  final quad = quadOf(outlineOf(region));
  if (quad == null) return null;
  final distances = [for (final corner in quad) distanceBetween(corner, lines.corner)];
  final nearest = distances.indexOf(distances.reduce(math.min));
  if (distances[nearest] > 2.5 * lines.moduleSide) return null;
  // The corner of the two solid lines is the bottom left corner, which is the last one.
  return [for (var i = 1; i <= 4; i++) quad[(nearest + i) % 4]];
}

/// Some dark cells next to each other in one row.
typedef _CellRun = ({int row, int first, int last});

/// The area around a code as cells. A cell is dark if one of its pixels has the color of the code.
final class _Cells {
  _Cells._(this._bitmap, this._isDark, {required this._box, required this._side, required this._reach})
    : _columns = (_box.right - _box.left) ~/ _side + 1,
      _rows = (_box.bottom - _box.top) ~/ _side + 1;

  factory _Cells.around(Bitmap bitmap, SolidLines lines, {required bool isDark}) {
    final (:top, :corner, :right, :moduleSide) = lines;
    final fourth = (x: top.x + right.x - corner.x, y: top.y + right.y - corner.y);
    final points = [top, corner, right, fourth];
    final (xs, ys) = ([for (final point in points) point.x], [for (final point in points) point.y]);
    final margin = 0.5 * math.max(distanceBetween(top, corner), distanceBetween(right, corner));
    int limit(double value, int last) => value.round().clamp(0, last);
    final side = math.max(1, moduleSide ~/ _cellsPerModule);
    return ._(
      bitmap,
      isDark,
      side: side,
      reach: (_maxGap * moduleSide / side).ceil() + 1,
      box: (
        left: limit(xs.reduce(math.min) - margin, bitmap.width - 1),
        top: limit(ys.reduce(math.min) - margin, bitmap.height - 1),
        right: limit(xs.reduce(math.max) + margin, bitmap.width - 1),
        bottom: limit(ys.reduce(math.max) + margin, bitmap.height - 1),
      ),
    );
  }

  final Bitmap _bitmap;
  final bool _isDark;
  final PixelBox _box;
  final int _side;
  final int _reach;
  final int _columns;
  final int _rows;

  late final Uint8List _colors = _readColors();

  Uint8List _readColors() {
    final colors = Uint8List(_columns * _rows);
    for (var y = _box.top; y <= _box.bottom; y++) {
      final row = (y - _box.top) ~/ _side * _columns;
      // Go from run to run, because a run of pixels fills all the cells from its start to its end.
      for (var x = _box.left; x <= _box.right;) {
        x += _bitmap.scanRun(x: x, y: y, xEnd: _box.right + 1, v: !_isDark);
        if (x > _box.right) break;
        final end = x + _bitmap.scanRun(x: x, y: y, xEnd: _box.right + 1, v: _isDark);
        colors.fillRange(row + (x - _box.left) ~/ _side, row + (end - 1 - _box.left) ~/ _side + 1, 1);
        x = end;
      }
    }
    return colors;
  }

  /// Returns the pixels of the code that has a dark cell near [start], or `null` if there is no such cell.
  Region? regionFrom(ImagePoint start) {
    final (column, row) = ((start.x - _box.left) ~/ _side, (start.y - _box.top) ~/ _side);
    final seen = Uint8List(_colors.length);
    final waiting = <_CellRun>[];
    _addNear((row: row, first: column, last: column), seen, out: waiting);
    if (waiting.isEmpty) return null;
    while (waiting.isNotEmpty) {
      _addNear(waiting.removeLast(), seen, out: waiting);
    }
    return regionIn(
      _bitmap,
      _box,
      isDark: _isDark,
      isPart: (x, y) => seen[(y - _box.top) ~/ _side * _columns + (x - _box.left) ~/ _side] == 1,
    );
  }

  /// The first dark cell that is not known yet, from each cell of a row to the right. Each row has one more cell, for its
  /// end.
  late final Int32List _next = _firstNext();

  Int32List _firstNext() {
    final next = Int32List((_columns + 1) * _rows);
    for (var row = 0; row < _rows; row++) {
      final start = row * (_columns + 1);
      next[start + _columns] = start + _columns;
      for (var column = _columns - 1; column >= 0; column--) {
        next[start + column] = start + column + 1 - _colors[row * _columns + column];
      }
    }
    return next;
  }

  /// Adds the dark cells near [run] that are not in [seen] to it and to [out].
  void _addNear(_CellRun run, Uint8List seen, {required List<_CellRun> out}) {
    final (:row, :first, :last) = run;
    final (left, right) = (math.max(0, first - _reach), math.min(_columns - 1, last + _reach));
    for (var y = math.max(0, row - _reach); y <= math.min(_rows - 1, row + _reach); y++) {
      final start = y * (_columns + 1);
      for (var at = _unknownFrom(start + left); at <= start + right; at = _unknownFrom(at)) {
        // The dark cells next to this cell have the same neighbors, so add all of them as one run.
        final from = at;
        while (at <= start + right && _next[at] == at) {
          seen[at - y] = 1;
          _next[at] = at + 1;
          at++;
        }
        out.add((row: y, first: from - start, last: at - 1 - start));
      }
    }
  }

  /// Follows the links from the position [at] to a dark cell that is not known, or to the end of the row.
  int _unknownFrom(int at) {
    var position = at;
    while (_next[position] != position) {
      position = _next[position] = _next[_next[position]];
    }
    return position;
  }
}
