import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_codes/src/core/image.dart';

/// The smallest side of a level, in pixels. The smallest code needs almost this number of pixels with its border.
const _minSide = 80;

/// An image whose sides are the sides of the source, divided by `scale`.
typedef PyramidLevel = ({CodeImage image, int scale});

/// Returns [image], and then copies that are 2, 4, 8 times smaller, and so on.
///
/// A large code is clear in a small copy. There, its modules are not larger than the area that the binarizer looks at,
/// and the average of the pixels removes noise.
///
/// The image must be grayscale, with no padding.
Iterable<PyramidLevel> pyramidOf(CodeImage image) sync* {
  var level = (image: image, scale: 1);
  yield level;
  while (math.min(level.image.width, level.image.height) >= 2 * _minSide) {
    level = (image: halve(level.image), scale: level.scale * 2);
    yield level;
  }
}

/// Returns [image] with half of its width and height. Each pixel is the average of 4 pixels.
///
/// The image must be grayscale, with no padding.
CodeImage halve(CodeImage image) {
  final width = image.width ~/ 2;
  final height = image.height ~/ 2;
  final out = Uint8List(width * height);
  // The words of the two images need a start at a multiple of 4.
  final isAligned = image.width & 7 == 0 && image.data.offsetInBytes & 3 == 0;
  isAligned ? _halveWords(image, height: height, out: .view(out.buffer)) : _halveBytes(image, height: height, out: out);
  return CodeImage(width: width, height: height, data: out, format: .grayscale);
}

void _halveBytes(CodeImage image, {required int height, required Uint8List out}) {
  final source = image.data;
  final width = image.width ~/ 2;
  for (var y = 0, next = 0; y < height; y++) {
    var above = 2 * y * image.width;
    var below = above + image.width;
    for (var x = 0; x < width; x++, above += 2, below += 2) {
      out[next++] = (source[above] + source[above + 1] + source[below] + source[below + 1] + 2) >> 2;
    }
  }
}

/// Does the same as [_halveBytes], but writes 4 pixels at the same time.
void _halveWords(CodeImage image, {required int height, required Uint32List out}) {
  final perRow = image.width >> 2;
  final words = Uint32List.view(image.data.buffer, image.data.offsetInBytes, 2 * height * perRow);
  for (var y = 0, next = 0; y < height; y++) {
    final start = 2 * y * perRow;
    for (var above = start; above < start + perRow; above += 2) {
      final below = above + perRow;
      out[next++] = _averagePair(words[above], words[below]) | _averagePair(words[above + 1], words[below + 1]) << 16;
    }
  }
}

/// Returns the averages of the two squares of 4 pixels in [above] and [below], in the first 16 bits.
@pragma('vm:prefer-inline')
int _averagePair(int above, int below) {
  // Each half of the sum has one square.
  final sums =
      (above & 0x00FF00FF) + (above >> 8 & 0x00FF00FF) + (below & 0x00FF00FF) + (below >> 8 & 0x00FF00FF) + 0x00020002;
  final averages = sums >> 2 & 0x00FF00FF;
  return (averages | averages >> 8) & 0xFFFF;
}
