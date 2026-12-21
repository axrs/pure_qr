import 'package:pure_qr/src/drawing.dart';
import 'package:pure_qr/src/image.dart';
import 'package:pure_qr/src/image_colors.dart';
import 'package:pure_qr/src/symbol.dart';

/// The smallest contrast ratio of [QrPicture.darkLevel] and [QrPicture.lightLevel].
const kMinPictureContrast = 3.0;

/// A picture that shows through a styled code.
///
/// Each module gets the mean color of the part of the picture under it. A dark module becomes darker until its
/// relative luminance is a maximum of [darkLevel]. A light module becomes lighter until its relative luminance is a
/// minimum of [lightLevel]. Thus the code keeps its contrast. The picture fills the square of the code, without the
/// quiet zone. If the picture is not square, its middle part fills the code.
final class QrPicture {
  /// Creates a picture.
  const QrPicture({required this.image, this.darkLevel = 0.1, this.lightLevel = 0.55});

  /// The pixels of the picture.
  final QrImage image;

  /// The largest relative luminance of a dark module, from 0 for black to 1 for white.
  final double darkLevel;

  /// The smallest relative luminance of a light module, from 0 for black to 1 for white.
  final double lightLevel;

  /// Returns a description of the first value that is not valid, or `null` if all the values are valid.
  ///
  /// The levels must be from 0 to 1, and their contrast ratio must be a minimum of [kMinPictureContrast].
  String? get problem {
    if (!(darkLevel >= 0 && lightLevel <= 1 && darkLevel < lightLevel)) {
      return 'the picture levels are $darkLevel and $lightLevel, but they must be 0 to 1, with the dark level first';
    }
    final ratio = (lightLevel + 0.05) / (darkLevel + 0.05);
    if (ratio < kMinPictureContrast) {
      return 'the contrast ratio of the picture levels is ${ratio.toStringAsFixed(2)}, less than $kMinPictureContrast';
    }
    return imageDataProblem(image, name: 'picture');
  }

  /// Returns the color of each module of [symbol], row after row. If [dark] is `true`, each color is in the range of a
  /// dark module. If not, each color is in the range of a light module.
  List<QrColor> colorsFor(QrSymbol symbol, {required bool dark}) {
    final n = symbol.size;
    final pixelsPerModule = (image.width < image.height ? image.width : image.height) / n;
    final left = (image.width - pixelsPerModule * n) / 2;
    final top = (image.height - pixelsPerModule * n) / 2;
    return [
      for (var y = 0; y < n; y++)
        for (var x = 0; x < n; x++)
          _adjust(
            onWhite(
              meanColorOf(
                image,
                from: (x: (left + x * pixelsPerModule).floor(), y: (top + y * pixelsPerModule).floor()),
                to: (x: (left + (x + 1) * pixelsPerModule).ceil(), y: (top + (y + 1) * pixelsPerModule).ceil()),
              ),
            ),
            dark: dark,
          ),
    ];
  }

  /// Returns [color] darker or lighter, so that its luminance is in the range of a dark or a light module.
  QrColor _adjust(QrColor color, {required bool dark}) {
    final luminance = luminanceOf(color);
    if (dark ? luminance <= darkLevel : luminance >= lightLevel) return color;
    // Find the largest change toward the color that keeps the luminance in the range.
    var (low, high) = (0.0, 1.0);
    for (var i = 0; i < 12; i++) {
      final middle = (low + high) / 2;
      final value = luminanceOf(_mix(color, toward: dark ? 0xFF000000 : 0xFFFFFFFF, keep: middle));
      if (dark ? value <= darkLevel : value >= lightLevel) {
        low = middle;
      } else {
        high = middle;
      }
    }
    return _mix(color, toward: dark ? 0xFF000000 : 0xFFFFFFFF, keep: low);
  }
}

/// Returns a color that has the part [keep] of [color] and the remainder of [toward].
QrColor _mix(QrColor color, {required QrColor toward, required double keep}) {
  var result = 0xFF000000;
  for (final shift in [16, 8, 0]) {
    final (a, b) = ((color >> shift) & 0xFF, (toward >> shift) & 0xFF);
    result |= (a * keep + b * (1 - keep)).round() << shift;
  }
  return result;
}
