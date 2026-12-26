import 'package:pure_codes/src/barcode/line_elements.dart';
import 'package:pure_codes/src/barcode/scan_line.dart';
import 'package:pure_codes/src/barcode/stripe_map.dart';
import 'package:pure_codes/src/core/bitmap.dart';
import 'package:pure_codes/src/core/brightness.dart';
import 'package:pure_codes/src/core/gray_view.dart';
import 'package:pure_codes/src/core/image.dart';
import 'package:pure_codes/src/core/measured_image.dart';
import 'package:pure_codes/src/core/pyramid.dart';
import 'package:pure_codes/src/core/region.dart';

/// The contrasts for [LineElements.find]. The first is for noise, and the second is for thin bars with blur.
const _clearContrast = 0.3;
const _faintContrast = 0.12;

/// The forms of an image that more than one scanner uses.
///
/// Each form is made at its first use. Thus a second kind of code does not need the time for the same work again.
final class SharedImage {
  /// Creates the forms of [_source]. Make sure that it has the data for its size, and that it is not too small.
  SharedImage(this._source);

  final CodeImage _source;

  /// The image with its full size.
  late final ImageLevel original = .new(grayOf(_source), 1, colorSpread: measureColorSpread(_source));

  /// The image, and then the smaller copies of [pyramidOf].
  Iterable<ImageLevel> get levels => [original].followedBy(_copies);

  late final List<ImageLevel> _copies = [
    for (final (:image, :scale) in pyramidOf(original.image).skip(1)) .new(image, scale),
  ];
}

/// One size of the image, in gray and in the forms that the scanners need.
final class ImageLevel {
  /// Creates a level. The sides of [image] are the sides of the source, divided by [scale].
  ///
  /// See [measureColorSpread] for the color spread.
  ImageLevel(this.image, this.scale, {this._colorSpread = 0});

  /// The pixels, in grayscale and with no padding.
  final CodeImage image;

  /// The size of a pixel of this level, in pixels of the source.
  final int scale;

  final double _colorSpread;

  /// The brightness between the pixels.
  late final GrayView gray = .new(image);

  /// The dark pixels.
  late final Bitmap bitmap = MeasuredImage.of(image, colorSpread: _colorSpread).toBitmap();

  /// The connected areas of [bitmap].
  late final RegionMap regions = .new(bitmap);

  /// The directions of the bars.
  late final StripeMap stripes = .of(image);

  /// The lines through the image in many directions, with the bars and the spaces on them.
  late final List<ScannedLine> lines = [
    for (final line in scanLinesOf(image.width, image.height)) .new(line, gray),
  ];

  /// The distance between two of the [lines].
  double get spacing => spacingOf(image.width, image.height);
}

/// A line through an image, with the bars and the spaces on it.
final class ScannedLine {
  /// Creates the line. The pixels are read at the first use.
  ScannedLine(this.line, this._gray);

  /// The position of the line.
  final ScanLine line;

  final GrayView _gray;

  /// The elements with a high contrast, which has less noise, and then those with a low contrast, for thin bars with blur.
  ///
  /// The list has only one item if the two contrasts give the same elements.
  late final List<LineElements> elements = _read();

  List<LineElements> _read() {
    final values = line.read(_gray);
    final range = rangeOf(values);
    final clear = LineElements.find(values, contrast: _clearContrast, range: range);
    final faint = LineElements.find(values, contrast: _faintContrast, range: range);
    return faint.length == clear.length ? [clear] : [clear, faint];
  }
}
