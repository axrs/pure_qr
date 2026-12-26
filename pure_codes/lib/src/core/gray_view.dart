import 'dart:typed_data';

import 'package:pure_codes/src/core/image.dart';
import 'package:pure_codes/src/core/image_point.dart';

/// The number of bits after the point in a position, and the integer for the distance 1.
const _positionBits = 16;
const _one = 1 << _positionBits;

/// Reads the brightness between the pixels of a grayscale image.
final class GrayView {
  /// Creates a view of [image]. The image must be grayscale, with no padding.
  GrayView(CodeImage image) : width = image.width, height = image.height, _data = image.data;

  /// The width of the image in pixels.
  final int width;

  /// The height of the image in pixels.
  final int height;

  final Uint8List _data;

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
    return above * (1 - dy) + below * dy;
  }

  /// Adds the brightness at each pixel of a line to [out], multiplied by [weight]. The line goes in the direction
  /// ([dx], [dy]) from [start].
  ///
  /// This is much faster than [at], because the positions are integers with 16 bits after the point.
  void addLine(
    ImagePoint start, {
    required double dx,
    required double dy,
    required double weight,
    required Float64List out,
  }) {
    final (data, stride) = (_data, width);
    final (maxX, maxY) = (((width - 1) << _positionBits) - 1, ((height - 1) << _positionBits) - 1);
    final (stepX, stepY) = ((dx * _one).round(), (dy * _one).round());
    var x = ((start.x - 0.5 + dx / 2) * _one).round();
    var y = ((start.y - 0.5 + dy / 2) * _one).round();
    final scale = weight / _one;
    for (var i = 0; i < out.length; i++, x += stepX, y += stepY) {
      final (inX, inY) = (_limitInt(x, maxX), _limitInt(y, maxY));
      final (partX, partY) = ((inX >> 8) & 0xFF, (inY >> 8) & 0xFF);
      final index = (inY >> _positionBits) * stride + (inX >> _positionBits);
      final top = data[index] * (256 - partX) + data[index + 1] * partX;
      final bottom = data[index + stride] * (256 - partX) + data[index + stride + 1] * partX;
      out[i] += (top * (256 - partY) + bottom * partY) * scale;
    }
  }
}

@pragma('vm:prefer-inline')
double _limit(double value, double max) {
  // The value can be not a number, if a transform is not possible.
  if (!(value > 0)) return 0;
  return value < max ? value : max;
}

@pragma('vm:prefer-inline')
int _limitInt(int value, int max) {
  if (value < 0) return 0;
  return value < max ? value : max;
}
