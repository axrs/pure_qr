import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/image.dart';

/// The number of light modules around a code that [RingSymbol] adds, if the caller does not give a number.
///
/// A code needs no quiet zone on light or dark paper. One module separates it from a picture or a text next to it.
const _defaultBorder = 1;

/// An encoded Ring Code.
final class RingSymbol {
  /// Creates a symbol for the [_modules] of a code, with its rings and no border.
  const RingSymbol(this._modules, {required this.parityPercent});

  final Bitmap _modules;

  /// The part of the words that are for the error correction, as a percentage.
  ///
  /// The decoder can repair half of this part, and almost all of it if the damage is an area with one color.
  final int parityPercent;

  /// The number of modules on each side, with the two rings.
  int get size => _modules.width;

  /// Returns `true` if the module at ([x], [y]) is dark. A module outside the code is light.
  bool isDark({required int x, required int y}) => _modules.isInside(x: x, y: y) && _modules.get(x: x, y: y);

  /// Returns the code as a new [Bitmap], with [border] light modules around it, and [scale] pixels for each module.
  ///
  /// A negative [border] is 0, and a [scale] less than 1 is 1.
  Bitmap toBitmap({int border = _defaultBorder, int scale = 1}) {
    final framed = _modules.border(size: math.max(0, border), v: false);
    return scale > 1 ? framed.scale(factor: scale) : framed;
  }

  /// Returns the code as a grayscale image, for example for `QrPng.encode`. The arguments are those of [toBitmap].
  QrImage toImage({int border = _defaultBorder, int scale = 8}) {
    final bitmap = toBitmap(border: border, scale: scale);
    final side = bitmap.width;
    final data = Uint8List(side * side);
    for (var i = 0; i < data.length; i++) {
      data[i] = bitmap.get(x: i % side, y: i ~/ side) ? 0 : 0xFF;
    }
    return QrImage(width: side, height: side, data: data, format: .grayscale);
  }

  /// Returns the code as SVG text, with [border] light modules around it. One unit of the drawing is one module.
  String toSvg({int border = _defaultBorder}) {
    final bitmap = toBitmap(border: border);
    final side = bitmap.width;
    final path = [
      for (var y = 0; y < side; y++)
        for (var x = 0; x < side; x++)
          if (bitmap.get(x: x, y: y)) 'M$x ${y}h1v1h-1z',
    ].join();
    return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 $side $side" shape-rendering="crispEdges">'
        '<path fill="#fff" d="M0 0h${side}v${side}H0z"/><path d="$path"/></svg>';
  }
}
