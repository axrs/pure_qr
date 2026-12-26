import 'dart:typed_data';

import 'package:pure_qr/src/image.dart';

/// Reads the brightness between the pixels of a grayscale image.
final class GrayView {
  /// Creates a view of [image]. The image must be grayscale, with no padding.
  GrayView(QrImage image) : this._(image.data, width: image.width, height: image.height, isNegative: false);

  GrayView._(this._data, {required this.width, required this.height, required this._isNegative});

  /// The width of the image in pixels.
  final int width;

  /// The height of the image in pixels.
  final int height;

  final Uint8List _data;
  final bool _isNegative;

  /// The view of the negative of the image. It has the same pixels in memory.
  late final GrayView negative = ._(_data, width: width, height: height, isNegative: !_isNegative);

  /// Returns the brightness at a position, from the 4 pixels around it. The center of the first pixel is (0.5, 0.5).
  ///
  /// A position outside the image has the brightness of the nearest pixel.
  double at(double x, double y) {
    final left = _limit(x - 0.5, width - 1.001);
    final top = _limit(y - 0.5, height - 1.001);
    final (column, row) = (left.toInt(), top.toInt());
    final (dx, dy) = (left - column, top - row);
    final index = row * width + column;
    final above = _data[index] * (1 - dx) + _data[index + 1] * dx;
    final below = _data[index + width] * (1 - dx) + _data[index + width + 1] * dx;
    final value = above * (1 - dy) + below * dy;
    return _isNegative ? 255 - value : value;
  }
}

@pragma('vm:prefer-inline')
double _limit(double value, double max) {
  // The value can be not a number, if a transform is not possible.
  if (!(value > 0)) return 0;
  return value < max ? value : max;
}
