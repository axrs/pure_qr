import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_codes/src/barcode/line_elements.dart';
import 'package:pure_codes/src/barcode/scan_line.dart';
import 'package:pure_codes/src/core/image.dart';

/// The side of a cell, in pixels, as a power of 2.
const _cellShift = 3;
const _cellSide = 1 << _cellShift;

/// The smallest strength of the direction of bars. It is 1 for perfect bars, and 0 for a texture with no direction.
const _minStrength = 0.3;

/// The cosine of the double of the largest angle between a line and the direction across the bars. The angle is 65°.
///
/// If the camera sees the code from the side, a line through all the bars can have a large angle.
const _minCosine = -0.65;

/// The number of edges one after the other that the map examines, and the smallest length of the sum of their directions.
///
/// The length of each direction is 1. The bars of a code are parallel, and the edges of most other things are not.
const _window = 10;
const _minStripes = 7.5;

/// The number of cells one after the other on a line that the map examines, and the smallest length of the sum of their
/// directions. The smallest code goes over 5 cells.
const _cellWindow = 8;
const _minCells = 4.5;

/// The margin of a part of a line, in comparison with the length of the part, and the smallest margin in pixels.
const _margin = 0.4;
const _minMargin = 24.0;

/// The directions in which the brightness of a grayscale image changes, for each cell of 8 x 8 pixels.
///
/// The bars of a barcode are parallel, so all the changes near them are in one direction. Most other textures have changes
/// in all the directions. Thus the scanner can refuse most of the lines before the slow work.
final class StripeMap {
  StripeMap._({required this._columns, required this._rows, required this._cosines, required this._sines});

  /// Measures the cells of [image]. The image must be grayscale, with no padding.
  factory StripeMap.of(CodeImage image) {
    final (columns, rows) = ((image.width - 1) >> _cellShift, (image.height - 1) >> _cellShift);
    final sums = Int32List(columns * rows * 3);
    for (var row = 0; row < rows; row++) {
      _addRow(image, row, columns: columns, sums: sums);
    }
    final cosines = Float32List(columns * rows);
    final sines = Float32List(columns * rows);
    for (var row = 0; row < rows; row++) {
      for (var column = 0; column < columns; column++) {
        _join(sums, column, row, size: (columns, rows), out: (cosines, sines));
      }
    }
    return ._(columns: columns, rows: rows, cosines: cosines, sines: sines);
  }

  final int _columns;
  final int _rows;

  /// The cosine and the sine of the double of the angle between the direction across the bars and the diagonal.
  ///
  /// The two values are 0 for a cell with no clear direction.
  final Float32List _cosines;
  final Float32List _sines;

  /// Returns `true` if [line] goes over enough cells with parallel bars for a barcode. This does not need the pixels.
  bool canHaveStripes(ScanLine line) {
    final (cosine, sine) = _angleOf(line);
    var (across, along) = (0.0, 0.0);
    for (var distance = _cellSide / 2; distance < line.length; distance += _cellSide) {
      final cell = _cellAt(line, distance);
      (across, along) = (across + _cosines[cell], along + _sines[cell]);
      if (distance > _cellWindow * _cellSide) {
        final old = _cellAt(line, distance - _cellWindow * _cellSide);
        (across, along) = (across - _cosines[old], along - _sines[old]);
      }
      final length = math.sqrt(across * across + along * along);
      if (length >= _minCells && across * cosine + along * sine >= _minCosine * length) return true;
    }
    return false;
  }

  /// Returns the parts of [line] that go over many parallel bars.
  ///
  /// The [elements] are the bars and spaces on the line. Each part has a margin for the quiet zones and for the bars that are
  /// not clear.
  List<ScanLine> stripesOn(ScanLine line, LineElements elements) {
    final (cosine, sine) = _angleOf(line);
    final LineElements(:edges, :length) = elements;
    final parts = <(double, double)>[];
    var (across, along) = (0.0, 0.0);
    for (var i = 1; i < length; i++) {
      final cell = _cellAt(line, edges[i]);
      (across, along) = (across + _cosines[cell], along + _sines[cell]);
      if (i > _window) {
        final old = _cellAt(line, edges[i - _window]);
        (across, along) = (across - _cosines[old], along - _sines[old]);
      }
      // The sum of the directions is long only if they are almost the same.
      final strength = math.sqrt(across * across + along * along);
      if (strength < _minStripes || across * cosine + along * sine < _minCosine * strength) continue;
      _addPart(parts, edges[math.max(1, i - _window + 1)], edges[i]);
    }
    return [for (final (from, to) in parts) line.part(from - _marginOf(from, to), to + _marginOf(from, to))];
  }

  /// Adds a part to the last part if they are near each other. If not, it is a new part.
  static void _addPart(List<(double, double)> parts, double from, double to) {
    if (parts.isNotEmpty) {
      final (first, last) = parts.last;
      if (from - last <= _marginOf(first, last)) {
        parts.last = (first, to);
        return;
      }
    }
    parts.add((from, to));
  }

  static double _marginOf(double from, double to) => math.max(_minMargin, _margin * (to - from));

  /// Returns the cosine and the sine of the double of the angle between [line] and the diagonal.
  (double, double) _angleOf(ScanLine line) => (2 * line.dx * line.dy, line.dx * line.dx - line.dy * line.dy);

  @pragma('vm:prefer-inline')
  int _cellAt(ScanLine line, double distance) {
    final column = (line.start.x + distance * line.dx).toInt() >> _cellShift;
    final row = (line.start.y + distance * line.dy).toInt() >> _cellShift;
    return (row < _rows ? row : _rows - 1) * _columns + (column < _columns ? column : _columns - 1);
  }
}

/// Adds the changes of the brightness to the cells of a [row].
///
/// The changes are along the two diagonals of 4 pixels. The [sums] of a cell are the two squares and the product.
///
/// The function examines each second position of a row of pixels. The next row has the positions between them. Thus it
/// finds each edge of a horizontal or a vertical bar, in half of the time.
void _addRow(CodeImage image, int row, {required int columns, required Int32List sums}) {
  final CodeImage(:data, :width) = image;
  for (var y = row * _cellSide; y < (row + 1) * _cellSide; y++) {
    var (index, cell) = (y * width + (y & 1), row * columns * 3);
    for (var column = 0; column < columns; column++, cell += 3) {
      var (first, second, product) = (0, 0, 0);
      for (final end = index + _cellSide; index < end; index += 2) {
        final down = data[index + width + 1] - data[index];
        final up = data[index + 1] - data[index + width];
        first += down * down;
        second += up * up;
        product += down * up;
      }
      sums[cell] += first;
      sums[cell + 1] += second;
      sums[cell + 2] += product;
    }
  }
}

/// Writes the direction of a cell from the [sums] of the cell and of the cells around it.
void _join(Int32List sums, int column, int row, {required (int, int) size, required (Float32List, Float32List) out}) {
  final (columns, rows) = size;
  var (first, second, product) = (0, 0, 0);
  for (var y = math.max(0, row - 1); y <= math.min(rows - 1, row + 1); y++) {
    for (var x = math.max(0, column - 1); x <= math.min(columns - 1, column + 1); x++) {
      final cell = (y * columns + x) * 3;
      first += sums[cell];
      second += sums[cell + 1];
      product += sums[cell + 2];
    }
  }
  final strength = math.sqrt((first - second) * (first - second) + 4.0 * product * product);
  if (strength <= _minStrength * (first + second)) return;
  out.$1[row * columns + column] = (first - second) / strength;
  out.$2[row * columns + column] = 2 * product / strength;
}
