import 'dart:math' as math;

import 'package:pure_codes/src/core/bitmap.dart';
import 'package:pure_codes/src/core/bitmap_image.dart';
import 'package:pure_codes/src/core/image.dart';

/// The number of light modules around a code, if the caller does not give a number. The standard needs two.
const _defaultBorder = 2;

/// The height of a row in modules, if the caller does not give a height. The standard needs three.
const _defaultRowHeight = 3;

/// An encoded PDF417.
final class Pdf417Symbol {
  /// Creates a symbol from the [widths] of the bars and the spaces of each row.
  const Pdf417Symbol({required this.columns, required this.errorLevel, required this.widths});

  /// The number of code words with data in a row.
  final int columns;

  /// The level of the error correction, from 0 to 8.
  final int errorLevel;

  /// The widths of the bars and the spaces of each row in modules. The first and the last of a row are bars.
  final List<List<int>> widths;

  /// The number of rows.
  int get rows => widths.length;

  /// The number of modules in a row, with no quiet zone.
  int get width => widths.first.fold(0, (sum, width) => sum + width);

  /// Returns the code as a new [Bitmap], with [scale] pixels for each module.
  ///
  /// Each row has a height of [rowHeight] modules, and the [border] is the number of light modules on each side. With a
  /// smaller number than the default, the code is hard to read.
  Bitmap toBitmap({int rowHeight = _defaultRowHeight, int border = _defaultBorder, int scale = 1}) {
    final (tall, side) = (math.max(1, rowHeight), math.max(0, border));
    final size = (width: width + 2 * side, height: rows * tall + 2 * side);
    final bitmap = Bitmap(width: size.width, height: size.height)..rectV(c: (x: 0, y: 0), size: size, v: false);
    for (final (row, widths) in this.widths.indexed) {
      var x = side;
      for (final (i, width) in widths.indexed) {
        if (i.isEven) bitmap.rectV(c: (x: x, y: side + row * tall), size: (width: width, height: tall), v: true);
        x += width;
      }
    }
    return scale > 1 ? bitmap.scale(factor: scale) : bitmap;
  }

  /// Returns the code as a grayscale image. The arguments are those of [toBitmap].
  CodeImage toImage({int rowHeight = _defaultRowHeight, int border = _defaultBorder, int scale = 4}) =>
      imageOfBitmap(toBitmap(rowHeight: rowHeight, border: border, scale: scale));

  /// Returns the code as SVG text. One unit of the drawing is one module. The arguments are those of [toBitmap].
  String toSvg({int rowHeight = _defaultRowHeight, int border = _defaultBorder}) =>
      svgOfBitmap(toBitmap(rowHeight: rowHeight, border: border));
}
