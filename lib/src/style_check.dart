import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_qr/src/decoder.dart';
import 'package:pure_qr/src/drawing.dart';
import 'package:pure_qr/src/image.dart';
import 'package:pure_qr/src/image_colors.dart';
import 'package:pure_qr/src/raster.dart';
import 'package:pure_qr/src/style.dart';
import 'package:pure_qr/src/symbol.dart';

/// A cause of a problem to scan a styled code.
enum QrStyleIssue {
  /// The dark colors and the light colors are too similar. Some scanners see one color.
  lowContrast,

  /// The modules are lighter than the background. Many scanners read only dark codes on a light background.
  inverted,

  /// The background is transparent. The code is easy to read only on a light surface.
  transparentBackground,

  /// The modules are less than half of their cell. A scanner must see the code from near.
  smallModules,

  /// The quiet zone is less than 2 modules. A scanner can confuse the code with what is around it.
  smallQuietZone,

  /// The style is not valid, for example a module size out of 0.3 to 1.
  invalidStyle,

  /// The error correction of the code cannot repair the modules under the logo. Use `QrLogo.encode` to get a code
  /// with sufficient error correction.
  logoTooLarge,

  /// The decoder of this package did not read the pixels of the code, or read other text.
  notDecoded,
}

/// A problem to scan a styled code, with a description.
typedef QrStyleWarning = ({QrStyleIssue issue, String message});

/// The smallest contrast ratio of the dark colors and the light colors.
const kMinStyleContrast = 3.0;

/// Finds the problems that make a styled code hard to scan.
abstract final class QrStyleCheck {
  /// Returns the problems of [symbol] in [style], or an empty list if there is none.
  ///
  /// The check examines the colors, the sizes and the quiet zone. If [decode] is `true`, it also draws the code with
  /// 3 and 6 pixels for each module, with and without blur, and decodes it with the decoder of this package. It also
  /// decodes the code with 4.3 and 8.6 pixels for each module. At these sizes, the edges of the shapes are not on
  /// the edges of pixels. Phone scanners are less tolerant than this decoder. Thus test a printed code with real
  /// phones too.
  static List<QrStyleWarning> of(QrSymbol symbol, QrStyle style, {bool decode = true}) {
    if (style.problem case final problem?) return [(issue: .invalidStyle, message: problem)];
    if (style.logo?.whyNotIn(symbol) case final reason?) return [(issue: .logoTooLarge, message: reason)];
    return [
      ..._colorWarnings(style),
      if (style.modules.size < 0.5)
        (issue: .smallModules, message: 'the module size is ${style.modules.size}, which is less than 0.5'),
      if (style.quietZone < 2)
        (issue: .smallQuietZone, message: 'the quiet zone is ${style.quietZone} modules, which is less than 2'),
      if (decode) ..._decodeWarnings(symbol, style),
    ];
  }
}

List<QrStyleWarning> _colorWarnings(QrStyle style) {
  final QrStyle(:background, :picture) = style;
  final light = [
    ...(background == null ? const [0xFFFFFFFF] : _colorsOf(background)).map(luminanceOf),
    ?picture?.lightLevel,
  ];
  final dark = [
    for (final fill in _darkFillsOf(style)) ..._colorsOf(fill).map(luminanceOf),
    ?picture?.darkLevel,
  ];
  final darkest = light.reduce(math.min);
  final lightest = dark.reduce(math.max);
  final ratio = (math.max(darkest, lightest) + 0.05) / (math.min(darkest, lightest) + 0.05);
  return [
    if (background == null) (issue: .transparentBackground, message: 'the background is transparent'),
    if (lightest > darkest) (issue: .inverted, message: 'a module color is lighter than a background color'),
    if (ratio < kMinStyleContrast)
      (issue: .lowContrast, message: 'the contrast ratio is ${ratio.toStringAsFixed(2)}, less than $kMinStyleContrast'),
  ];
}

/// Returns each fill of [style] that must be dark.
///
/// With a picture, the fill of the modules paints only the finder patterns that have no fill of their own.
List<QrFill> _darkFillsOf(QrStyle style) {
  final QrStyle(:finders, :modules, :picture) = style;
  return [
    if (picture == null || finders.ringFill == null) modules.fill,
    if (picture == null) ?modules.accentFill,
    ?finders.ringFill,
    ?finders.centerFill,
    ?finders.ringAccentFill,
    ?finders.centerAccentFill,
  ];
}

List<QrColor> _colorsOf(QrFill fill) => switch (fill) {
  QrSolidFill(:final color) => [color],
  QrCellColors(:final colors) => colors,
  QrLinearGradient(:final stops) || QrRadialGradient(:final stops) => [for (final stop in stops) stop.color],
};

/// The pixels for each module and the blur of the decode checks.
///
/// A size that is not a whole number puts the edges of the shapes between pixels. A thin gap then can make a
/// light pixel. A thin gap can also go away.
const _decodeChecks = [
  (pixels: 6.0, blur: false),
  (pixels: 6.0, blur: true),
  (pixels: 3.0, blur: false),
  (pixels: 3.0, blur: true),
  (pixels: 4.3, blur: false),
  (pixels: 8.6, blur: false),
];

List<QrStyleWarning> _decodeWarnings(QrSymbol symbol, QrStyle style) {
  final drawing = style.draw(symbol).valueOrNull;
  if (drawing == null) return const [];
  final text = _textOf(symbol);
  return [
    for (final (:pixels, :blur) in _decodeChecks)
      if (!_reads(drawing, text, size: (drawing.size * pixels).round(), blur: blur))
        (
          issue: .notDecoded,
          message:
              'the decoder did not read the code with ${_number(pixels)} pixels for each module'
              '${blur ? ' and a blur' : ''}',
        ),
  ];
}

/// Returns [value] with no decimal part if it is a whole number.
String _number(double value) => value == value.roundToDouble() ? value.toInt().toString() : value.toString();

/// Returns the text of [symbol]: the text of its plain bitmap, as the decoder reads it.
String? _textOf(QrSymbol symbol) => QrDecoder.decodeBitmap(symbol.toBitmap(border: 0)).valueOrNull?.text;

bool _reads(QrDrawing drawing, String? text, {required int size, required bool blur}) {
  final pixels = _grayOnWhite(QrRaster.of(drawing, size: size));
  final image = QrImage(width: size, height: size, data: blur ? _blurred(pixels, size) : pixels, format: .grayscale);
  final results = QrDecoder.decode(image).valueOrNull ?? const [];
  return results.any((result) => result.text == text);
}

/// Returns the brightness of each pixel of an RGBA [image], on a white surface.
Uint8List _grayOnWhite(QrImage image) {
  final data = image.data;
  final gray = Uint8List(image.width * image.height);
  for (var i = 0; i < gray.length; i++) {
    final alpha = data[i * 4 + 3] / 255;
    final value = 0.299 * data[i * 4] + 0.587 * data[i * 4 + 1] + 0.114 * data[i * 4 + 2];
    gray[i] = (value * alpha + 255 * (1 - alpha)).round();
  }
  return gray;
}

/// Returns [pixels] with a blur of 3 x 3 pixels, as a camera that is a little out of focus.
Uint8List _blurred(Uint8List pixels, int side) {
  final out = Uint8List(pixels.length);
  for (var y = 0; y < side; y++) {
    for (var x = 0; x < side; x++) {
      var (sum, count) = (0, 0);
      for (var dy = math.max(0, y - 1); dy <= math.min(side - 1, y + 1); dy++) {
        for (var dx = math.max(0, x - 1); dx <= math.min(side - 1, x + 1); dx++) {
          sum += pixels[dy * side + dx];
          count++;
        }
      }
      out[y * side + x] = sum ~/ count;
    }
  }
  return out;
}
