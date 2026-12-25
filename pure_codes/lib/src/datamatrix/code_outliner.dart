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
      for (var x = _box.left; x <= _box.right; x++) {
        if (_bitmap.get(x: x, y: y) == _isDark) colors[row + (x - _box.left) ~/ _side] = 1;
      }
    }
    return colors;
  }

  /// Returns the pixels of the code that has a dark cell near [start], or `null` if there is no such cell.
  Region? regionFrom(ImagePoint start) {
    final (column, row) = ((start.x - _box.left) ~/ _side, (start.y - _box.top) ~/ _side);
    final seen = Uint8List(_colors.length);
    final waiting = _darkNear(column, row, seen).toList();
    if (waiting.isEmpty) return null;
    while (waiting.isNotEmpty) {
      final cell = waiting.removeLast();
      waiting.addAll(_darkNear(cell % _columns, cell ~/ _columns, seen));
    }
    return regionIn(
      _bitmap,
      _box,
      isDark: _isDark,
      isPart: (x, y) => seen[(y - _box.top) ~/ _side * _columns + (x - _box.left) ~/ _side] == 1,
    );
  }

  /// Returns the dark cells near a cell that are not in [seen], and adds them to it.
  List<int> _darkNear(int column, int row, Uint8List seen) {
    final cells = [
      for (var y = math.max(0, row - _reach); y <= math.min(_rows - 1, row + _reach); y++)
        for (var x = math.max(0, column - _reach); x <= math.min(_columns - 1, column + _reach); x++)
          if (_colors[y * _columns + x] == 1 && seen[y * _columns + x] == 0) y * _columns + x,
    ];
    for (final cell in cells) {
      seen[cell] = 1;
    }
    return cells;
  }
}
