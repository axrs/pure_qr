import 'dart:math' as math;

import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/compact/compact_version.dart';
import 'package:pure_qr/src/info.dart';

/// The width of the quiet zone that the standards need, in modules.
const _defaultBorder = 2;

/// An encoded Micro QR code or rMQR code.
final class CompactQrSymbol {
  /// Creates a symbol from its [_modules], with no quiet zone.
  const CompactQrSymbol(this._modules, {required this.format, required this.name, required this.ecc});

  final Bitmap _modules;

  /// The kind of code.
  final CompactQrFormat format;

  /// The name of the size in the standard, for example `M3` or `R11x43`.
  final String name;

  /// The error correction level, or `null` for the size `M1`. A decoder can find an error in `M1`, but not repair it.
  final ErrorCorrection? ecc;

  /// The number of modules in a row, with no quiet zone.
  int get width => _modules.width;

  /// The number of rows, with no quiet zone.
  int get height => _modules.height;

  /// Returns `true` if the module at ([x], [y]) is dark. A module outside the code is light.
  bool isDark({required int x, required int y}) =>
      x >= 0 && y >= 0 && x < width && y < height && _modules.get(x: x, y: y);

  /// Returns the code as a new [Bitmap], with a quiet zone of [border] modules, and [scale] pixels for each module.
  ///
  /// A negative [border] is 0, and a [scale] less than 1 is 1.
  Bitmap toBitmap({int border = _defaultBorder, int scale = 1}) {
    final framed = _modules.border(size: math.max(0, border), v: false);
    return scale > 1 ? framed.scale(factor: scale) : framed;
  }

  /// Returns the code as SVG text, with a quiet zone of [border] modules. One unit of the drawing is one module.
  String toSvg({int border = _defaultBorder}) {
    final side = math.max(0, border);
    final (w, h) = (width + 2 * side, height + 2 * side);
    final path = [
      for (var y = 0; y < height; y++)
        for (var x = 0; x < width; x++)
          if (isDark(x: x, y: y)) 'M${x + side} ${y + side}h1v1h-1z',
    ].join();
    return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 $w $h" shape-rendering="crispEdges">'
        '<path fill="#fff" d="M0 0h${w}v${h}H0z"/><path d="$path"/></svg>';
  }
}
