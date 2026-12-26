import 'dart:math';
import 'dart:typed_data';

/// The brightness of each pixel of a photo.
final class GrayImage {
  /// Creates an image from the brightness of its [pixels].
  GrayImage(this.width, this.height, this.pixels);

  /// Reads the pixels of a canvas: red, green, blue and alpha.
  factory GrayImage.fromRgba(int width, int height, Uint8List rgba) {
    final pixels = Uint8List(width * height);
    for (var i = 0; i < pixels.length; i++) {
      pixels[i] = (77 * rgba[4 * i] + 150 * rgba[4 * i + 1] + 29 * rgba[4 * i + 2]) >> 8;
    }
    return GrayImage(width, height, pixels);
  }

  /// The number of columns.
  final int width;

  /// The number of rows.
  final int height;

  /// The brightness, one row after the other.
  final Uint8List pixels;

  /// Gives the brightness between pixels. The center of the first pixel is (0.5, 0.5). Outside it is white.
  double at(double x, double y) {
    final left = (x - 0.5).floor();
    final top = (y - 0.5).floor();
    if (left < 0 || top < 0 || left + 1 >= width || top + 1 >= height) return 255;
    final a = x - 0.5 - left;
    final b = y - 0.5 - top;
    final i = top * width + left;
    return (pixels[i] * (1 - a) + pixels[i + 1] * a) * (1 - b) +
        (pixels[i + width] * (1 - a) + pixels[i + width + 1] * a) * b;
  }

  /// Copies a square with the center ([x], [y]) and the [side], and makes it smaller by [scale], from 0 to 1.
  ///
  /// Each new pixel is the average of the pixels that it covers. Outside the image it is a medium gray.
  GrayImage crop(double x, double y, double side, double scale) {
    final size = max(1, (side * scale).round());
    final out = Uint8List(size * size);
    final samples = (1 / scale).ceil();
    for (var row = 0; row < size; row++) {
      for (var column = 0; column < size; column++) {
        out[row * size + column] = _average(x - side / 2 + column / scale, y - side / 2 + row / scale, scale, samples);
      }
    }
    return GrayImage(size, size, out);
  }

  int _average(double x, double y, double scale, int samples) {
    var sum = 0;
    for (var j = 0; j < samples; j++) {
      final row = (y + (j + 0.5) / samples / scale).floor();
      for (var i = 0; i < samples; i++) {
        final column = (x + (i + 0.5) / samples / scale).floor();
        final isInside = row >= 0 && column >= 0 && row < height && column < width;
        sum += isInside ? pixels[row * width + column] : 128;
      }
    }
    return sum ~/ (samples * samples);
  }
}
