import 'dart:math' as math;

import 'package:pure_codes/src/barcode/barcode_format.dart';
import 'package:pure_codes/src/core/bitmap.dart';
import 'package:pure_codes/src/core/bitmap_image.dart';
import 'package:pure_codes/src/core/image.dart';

/// The height of the bars in modules, if the caller does not give a height.
const _defaultHeight = 60;

/// An encoded barcode.
final class BarcodeSymbol {
  /// Creates a symbol from the [widths] of its bars and spaces.
  const BarcodeSymbol({required this.format, required this.text, required this.widths});

  /// The kind of barcode.
  final BarcodeFormat format;

  /// The text of the code, with its check digit if the format has one.
  final String text;

  /// The widths of the bars and the spaces in modules, from left to right. The first and the last are bars.
  final List<int> widths;

  /// The number of modules from the first bar to the last bar, with no quiet zone.
  int get width => widths.fold(0, (sum, width) => sum + width);

  /// Returns the code as a new [Bitmap], with [scale] pixels for each module.
  ///
  /// The bars have a [height] in modules. The [quietZone] is the number of light modules at the left and at the right.
  /// Without it, the code gets the quiet zone of its format. A smaller number makes the code hard to read.
  Bitmap toBitmap({int height = _defaultHeight, int? quietZone, int scale = 1}) {
    final border = math.max(0, quietZone ?? format.quietZone);
    final size = (width: width + 2 * border, height: math.max(1, height));
    final bitmap = Bitmap(width: size.width, height: size.height)..rectV(c: (x: 0, y: 0), size: size, v: false);
    for (final (:x, :width) in _bars) {
      bitmap.rectV(c: (x: border + x, y: 0), size: (width: width, height: size.height), v: true);
    }
    return scale > 1 ? bitmap.scale(factor: scale) : bitmap;
  }

  /// Returns the code as a grayscale image. The arguments are those of [toBitmap].
  CodeImage toImage({int height = _defaultHeight, int? quietZone, int scale = 4}) =>
      imageOfBitmap(toBitmap(height: height, quietZone: quietZone, scale: scale));

  /// Returns the code as SVG text. One unit of the drawing is one module. The arguments are those of [toBitmap].
  String toSvg({int height = _defaultHeight, int? quietZone}) {
    final border = math.max(0, quietZone ?? format.quietZone);
    final (full, tall) = (width + 2 * border, math.max(1, height));
    final path = [for (final (:x, :width) in _bars) 'M${border + x} 0h${width}v${tall}h-${width}z'].join();
    return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 $full $tall" shape-rendering="crispEdges">'
        '<path fill="#fff" d="M0 0h${full}v${tall}H0z"/><path d="$path"/></svg>';
  }

  Iterable<({int x, int width})> get _bars sync* {
    var x = 0;
    for (final (i, width) in widths.indexed) {
      if (i.isEven) yield (x: x, width: width);
      x += width;
    }
  }
}
