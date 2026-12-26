import 'dart:math' as math;

import 'package:pure_codes/src/core/bitmap.dart';
import 'package:pure_codes/src/core/bitmap_image.dart';
import 'package:pure_codes/src/core/image.dart';

/// The number of light cells around a marker, if the caller does not give a number.
const _defaultBorder = 1;

/// An ArUco marker or an AprilTag.
final class ArucoSymbol {
  /// Creates a symbol for the [_modules] of a marker, with its dark border.
  const ArucoSymbol(this._modules);

  final Bitmap _modules;

  /// The number of cells on each side, with the dark border.
  int get size => _modules.width;

  /// Returns `true` if the cell at ([x], [y]) is dark. A cell outside the marker is light.
  bool isDark({required int x, required int y}) => _modules.isInside(x: x, y: y) && _modules.get(x: x, y: y);

  /// Returns the marker as a new [Bitmap], with [border] light cells around it, and [scale] pixels for each cell.
  ///
  /// Do not print a marker on a dark background without a light border. The decoder must see the edge of the marker.
  Bitmap toBitmap({int border = _defaultBorder, int scale = 1}) {
    final framed = _modules.border(size: math.max(0, border), v: false);
    return scale > 1 ? framed.scale(factor: scale) : framed;
  }

  /// Returns the marker as a grayscale image. The arguments are those of [toBitmap].
  CodeImage toImage({int border = _defaultBorder, int scale = 16}) =>
      imageOfBitmap(toBitmap(border: border, scale: scale));

  /// Returns the marker as SVG text, with [border] light cells around it. One unit of the drawing is one cell.
  String toSvg({int border = _defaultBorder}) => svgOfBitmap(toBitmap(border: border));
}
