import 'dart:math' as math;

import 'package:pure_codes/src/barcode/barcode_format.dart';
import 'package:pure_codes/src/barcode/barcode_label.dart';
import 'package:pure_codes/src/core/bitmap.dart';
import 'package:pure_codes/src/core/bitmap_image.dart';
import 'package:pure_codes/src/core/image.dart';
import 'package:pure_codes/src/core/line_font.dart';

/// The height of the bars in modules, if the caller does not give a height.
const _defaultHeight = 60;

/// The size of a drawing, its bars, and the characters below them, in modules.
typedef _Drawing = ({int width, int height, List<({int x, int width, int height})> bars, List<Glyph> glyphs});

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
  ///
  /// If [showText] is `true`, the [text] is below the bars. For the EAN and UPC formats, each digit is below its bars, as
  /// on a product. Use [label] to write a different text there, for example a GS1-128 with brackets around the
  /// identifiers. The text makes the bitmap higher, and does not make the bars shorter. A character that is not in ASCII
  /// is a question mark.
  Bitmap toBitmap({
    int height = _defaultHeight,
    int? quietZone,
    int scale = 1,
    bool showText = false,
    String? label,
  }) {
    final drawing = _draw(height, quietZone, showText ? label ?? text : label);
    final (:width, height: full, :bars, :glyphs) = drawing;
    final modules = Bitmap(width: width, height: full)
      ..rectV(c: (x: 0, y: 0), size: (width: width, height: full), v: false);
    for (final (:x, width: size, height: length) in bars) {
      modules.rectV(c: (x: x, y: 0), size: (width: size, height: length), v: true);
    }
    final factor = math.max(1, scale);
    final bitmap = factor > 1 ? modules.scale(factor: factor) : modules;
    drawGlyphs(bitmap, glyphs, scale: factor);
    return bitmap;
  }

  /// Returns the code as a grayscale image. The arguments are those of [toBitmap].
  CodeImage toImage({
    int height = _defaultHeight,
    int? quietZone,
    int scale = 4,
    bool showText = false,
    String? label,
  }) => imageOfBitmap(
    toBitmap(height: height, quietZone: quietZone, scale: scale, showText: showText, label: label),
  );

  /// Returns the code as SVG text. One unit of the drawing is one module. The arguments are those of [toBitmap].
  ///
  /// The text is a set of lines, so the drawing does not need a font.
  String toSvg({int height = _defaultHeight, int? quietZone, bool showText = false, String? label}) {
    final drawing = _draw(height, quietZone, showText ? label ?? text : label);
    final (:width, height: full, :bars, :glyphs) = drawing;
    final path = [
      for (final (:x, width: size, height: length) in bars) 'M$x 0h${size}v${length}h-${size}z',
    ].join();
    final characters = glyphs.isEmpty
        ? ''
        : '<path fill="none" stroke="#000" stroke-width="1" stroke-linecap="round" stroke-linejoin="round" '
              'shape-rendering="geometricPrecision" d="${svgPathOf(glyphs)}"/>';
    return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 $width $full" shape-rendering="crispEdges">'
        '<path fill="#fff" d="M0 0h${width}v${full}H0z"/><path d="$path"/>$characters</svg>';
  }

  /// Returns the positions of the bars and of the characters of [shown]. If it is `null`, there is no text.
  _Drawing _draw(int height, int? quietZone, String? shown) {
    final tall = math.max(1, height);
    final label = _labelOf(shown);
    final border = math.max(math.max(0, quietZone ?? format.quietZone), label?.quietZone ?? 0);
    int lengthOf(int x) => label != null && label.isLongBar(x) ? tall + label.longBar : tall;
    return (
      width: width + 2 * border,
      height: tall + (label?.height ?? 0),
      bars: [for (final (:x, :width) in _bars) (x: border + x, width: width, height: lengthOf(x))],
      glyphs: [
        for (final (:character, :x, :y) in label?.glyphs ?? const <Glyph>[])
          (character: character, x: border + x, y: tall + y),
      ],
    );
  }

  /// The digits have their special positions only if the caller does not give a different text.
  BarcodeLabel? _labelOf(String? shown) {
    if (shown == null) return null;
    final digits = shown == text ? digitLabelOf(text, format) : null;
    return digits ?? centeredLabelOf(shown, width: width);
  }

  Iterable<({int x, int width})> get _bars sync* {
    var x = 0;
    for (final (i, width) in widths.indexed) {
      if (i.isEven) yield (x: x, width: width);
      x += width;
    }
  }
}
