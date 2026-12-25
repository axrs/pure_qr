import 'dart:math' as math;

import 'package:pure_codes/src/core/bitmap.dart';
import 'package:pure_codes/src/core/bitmap_image.dart';
import 'package:pure_codes/src/core/image.dart';

/// The number of light modules around a code, if the caller does not give a number. The standard needs one.
const _defaultBorder = 1;

/// An encoded Data Matrix.
final class DataMatrixSymbol {
  /// Creates a symbol for the [_modules] of a code, with no border.
  const DataMatrixSymbol(this._modules);

  final Bitmap _modules;

  /// The number of modules in a row.
  int get columns => _modules.width;

  /// The number of modules in a column.
  int get rows => _modules.height;

  /// Returns `true` if the module at ([x], [y]) is dark. A module outside the code is light.
  bool isDark({required int x, required int y}) => _modules.isInside(x: x, y: y) && _modules.get(x: x, y: y);

  /// Returns the code as a new [Bitmap], with [border] light modules around it, and [scale] pixels for each module.
  Bitmap toBitmap({int border = _defaultBorder, int scale = 1}) {
    final framed = _modules.border(size: math.max(0, border), v: false);
    return scale > 1 ? framed.scale(factor: scale) : framed;
  }

  /// Returns the code as a grayscale image. The arguments are those of [toBitmap].
  CodeImage toImage({int border = _defaultBorder, int scale = 8}) =>
      imageOfBitmap(toBitmap(border: border, scale: scale));

  /// Returns the code as SVG text, with [border] light modules around it. One unit of the drawing is one module.
  String toSvg({int border = _defaultBorder}) => svgOfBitmap(toBitmap(border: border));
}
