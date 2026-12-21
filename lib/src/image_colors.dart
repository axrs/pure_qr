import 'dart:math' as math;

import 'package:pure_qr/src/drawing.dart';
import 'package:pure_qr/src/image.dart';

/// Returns the relative luminance of [color] on white, from 0 for black to 1 for white, as in WCAG 2.
double luminanceOf(QrColor color) {
  final alpha = ((color >> 24) & 0xFF) / 255;
  double channel(int shift) {
    final value = (((color >> shift) & 0xFF) * alpha + 255 * (1 - alpha)) / 255;
    return value <= 0.04045 ? value / 12.92 : math.pow((value + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * channel(16) + 0.7152 * channel(8) + 0.0722 * channel(0);
}

/// Returns the mean color of the pixels of [image] from [from] to [to], without [to]. The color has no
/// premultiplied alpha.
QrColor meanColorOf(QrImage image, {required ({int x, int y}) from, required ({int x, int y}) to}) {
  final sums = [0.0, 0.0, 0.0, 0.0];
  var count = 0;
  for (var y = math.max(0, from.y); y < math.min(image.height, math.max(to.y, from.y + 1)); y++) {
    for (var x = math.max(0, from.x); x < math.min(image.width, math.max(to.x, from.x + 1)); x++) {
      final color = pixelColorOf(image, x, y);
      final alpha = (color >> 24) & 0xFF;
      for (var channel = 0; channel < 3; channel++) {
        sums[channel] += ((color >> (16 - 8 * channel)) & 0xFF) * alpha;
      }
      sums[3] += alpha;
      count++;
    }
  }
  if (count == 0 || sums[3] == 0) return 0;
  final (r, g, b) = (sums[0] ~/ sums[3], sums[1] ~/ sums[3], sums[2] ~/ sums[3]);
  return ((sums[3] / count).round() << 24) | (r << 16) | (g << 8) | b;
}

/// Returns the color of the pixel at ([x], [y]) of [image], as 0xAARRGGBB.
QrColor pixelColorOf(QrImage image, int x, int y) {
  final i = y * image.bytesPerRow + x * image.pixelStride;
  final d = image.data;
  return switch (image.format) {
    .grayscale => 0xFF000000 | d[i] << 16 | d[i] << 8 | d[i],
    .rgb => 0xFF000000 | d[i] << 16 | d[i + 1] << 8 | d[i + 2],
    .rgba => d[i + 3] << 24 | d[i] << 16 | d[i + 1] << 8 | d[i + 2],
  };
}

/// Returns a description of the problem if the data of [image] does not agree with its size and format, or `null`.
///
/// The description calls the image [name].
String? imageDataProblem(QrImage image, {required String name}) {
  final QrImage(:width, :height, :data, :bytesPerRow, :pixelStride) = image;
  final isValid = width > 0 && height > 0 && pixelStride >= image.bytesPerPixel && bytesPerRow > 0;
  if (isValid && data.length >= (height - 1) * bytesPerRow + width * pixelStride) return null;
  return 'the $name of ${width}x$height does not agree with its data';
}

/// Returns [color] on white, with no transparency.
QrColor onWhite(QrColor color) {
  final alpha = ((color >> 24) & 0xFF) / 255;
  var result = 0xFF000000;
  for (final shift in [16, 8, 0]) {
    result |= (((color >> shift) & 0xFF) * alpha + 255 * (1 - alpha)).round() << shift;
  }
  return result;
}
