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
  final source = image.data;
  final width = image.width ~/ 2;
  final height = image.height ~/ 2;
  final out = Uint8List(width * height);
  for (var y = 0, next = 0; y < height; y++) {
    var above = 2 * y * image.width;
    var below = above + image.width;
    for (var x = 0; x < width; x++, above += 2, below += 2) {
      out[next++] = (source[above] + source[above + 1] + source[below] + source[below + 1] + 2) >> 2;
    }
  }
  return CodeImage(width: width, height: height, data: out, format: .grayscale);
}
