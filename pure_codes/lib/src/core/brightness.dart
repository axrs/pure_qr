import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_codes/src/core/image.dart';

/// Returns [image] in grayscale with no padding. If it has this form, the result has the same data.
CodeImage grayOf(CodeImage image) {
  final CodeImage(:width, :height) = image;
  if (image.format == .grayscale && image.pixelStride == 1 && image.bytesPerRow == width) return image;
  final data = Uint8List(width * height);
  writeBrightness(image, out: data);
  return CodeImage(width: width, height: height, data: data, format: .grayscale);
}

/// Writes the brightness of each pixel of [image] to [out], with no padding between the rows.
///
/// The brightness is `(red + 2 * green + blue) / 4`.
void writeBrightness(CodeImage image, {required Uint8List out}) {
  final isPacked = image.pixelStride == image.bytesPerPixel && image.bytesPerRow == image.width * image.pixelStride;
  final isAligned = image.data.offsetInBytes & 3 == 0;
  switch (image.format) {
    case .grayscale when isPacked:
      out.setRange(0, image.width * image.height, image.data);
    case .grayscale when image.pixelStride == 1:
      _copyRows(image, out);
    case .grayscale:
      _copyGray(image, out);
    case .rgba when isPacked && isAligned:
      _mixWords(image, out);
    case .rgba when image.pixelStride == 4 && image.bytesPerRow & 3 == 0 && isAligned:
      _mixRows(image, out);
    case .rgb || .rgba:
      _mixBytes(image, out);
  }
}

/// Copies each row of [image], without the padding at its end.
void _copyRows(CodeImage image, Uint8List out) {
  final CodeImage(:width, :height, :data, :bytesPerRow) = image;
  for (var y = 0; y < height; y++) {
    out.setRange(y * width, (y + 1) * width, data, y * bytesPerRow);
  }
}

void _copyGray(CodeImage image, Uint8List out) {
  var next = 0;
  for (var y = 0; y < image.height; y++) {
    for (var x = 0; x < image.width; x++) {
      out[next++] = image.data[y * image.bytesPerRow + x * image.pixelStride];
    }
  }
}

void _mixBytes(CodeImage image, Uint8List out) {
  final CodeImage(:data, :pixelStride) = image;
  var next = 0;
  for (var y = 0; y < image.height; y++) {
    var position = y * image.bytesPerRow;
    for (var x = 0; x < image.width; x++, position += pixelStride) {
      out[next++] = (data[position] + 2 * data[position + 1] + data[position + 2]) >> 2;
    }
  }
}

/// Does the same as [_mixBytes], but reads a pixel with one read. The rows of [image] can have padding.
void _mixRows(CodeImage image, Uint8List out) {
  final CodeImage(:width, :height, :data) = image;
  final stride = image.bytesPerRow >> 2;
  final pixels = Uint32List.view(data.buffer, data.offsetInBytes, (height - 1) * stride + width);
  for (var y = 0, next = 0; y < height; y++) {
    for (var i = y * stride; i < y * stride + width; i++) {
      out[next++] = _mixWord(pixels[i]);
    }
  }
}

/// Does the same as [_mixBytes], but reads a pixel with one read, and writes 4 pixels with one write.
void _mixWords(CodeImage image, Uint8List out) {
  final count = image.width * image.height;
  final pixels = Uint32List.view(image.data.buffer, image.data.offsetInBytes, count);
  _mixGroups(pixels, out: .view(out.buffer, out.offsetInBytes, count >> 2));
  for (var i = count & ~3; i < count; i++) {
    out[i] = _mixWord(pixels[i]);
  }
}

/// Writes the brightness of each full group of 4 [pixels] to a word of [out].
void _mixGroups(Uint32List pixels, {required Uint32List out}) {
  for (var i = 0, word = 0; word < out.length; i += 4, word++) {
    out[word] =
        _mixWord(pixels[i]) |
        (_mixWord(pixels[i + 1]) << 8) |
        (_mixWord(pixels[i + 2]) << 16) |
        (_mixWord(pixels[i + 3]) << 24);
  }
}

@pragma('vm:prefer-inline')
int _mixWord(int pixel) => ((pixel & 0xFF) + (((pixel >> 8) & 0xFF) << 1) + ((pixel >> 16) & 0xFF)) >> 2;

/// The distance between the pixels that [measureColorSpread] reads.
const _spreadStep = 16;

/// Returns the average difference between the largest and the smallest color of a pixel. It is 0 for a gray image.
double measureColorSpread(CodeImage image) {
  if (image.format == .grayscale) return 0;
  var sum = 0;
  var count = 0;
  for (var y = 0; y < image.height; y += _spreadStep) {
    for (var x = 0; x < image.width; x += _spreadStep) {
      sum += _spreadAt(image.data, y * image.bytesPerRow + x * image.pixelStride);
      count++;
    }
  }
  return sum / count;
}

int _spreadAt(Uint8List data, int position) {
  final red = data[position];
  final green = data[position + 1];
  final blue = data[position + 2];
  return math.max(red, math.max(green, blue)) - math.min(red, math.min(green, blue));
}
