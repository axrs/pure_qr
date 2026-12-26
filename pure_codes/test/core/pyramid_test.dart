import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_codes/pure_codes.dart';
import 'package:pure_codes/src/core/pyramid.dart';
import 'package:test/test.dart';

int _averageAt(CodeImage image, int x, int y) {
  final i = 2 * y * image.width + 2 * x;
  final data = image.data;
  return (data[i] + data[i + 1] + data[i + image.width] + data[i + image.width + 1] + 2) >> 2;
}

void main() {
  for (final (width, height) in [(16, 6), (24, 7), (18, 6), (13, 5)]) {
    test('halves $width x $height pixels', () {
      final random = math.Random(5);
      // Only 0 and 255 show a sum that goes into the next pixel.
      for (final values in [
        [0, 255],
        [for (var i = 0; i < 256; i++) i],
      ]) {
        final data = Uint8List.fromList([
          for (var i = 0; i < width * height; i++) values[random.nextInt(values.length)],
        ]);
        final image = CodeImage(width: width, height: height, data: data, format: .grayscale);
        final half = halve(image);
        expect((half.width, half.height), (width ~/ 2, height ~/ 2));
        expect(half.data, [
          for (var y = 0; y < height ~/ 2; y++)
            for (var x = 0; x < width ~/ 2; x++) _averageAt(image, x, y),
        ]);
      }
    });
  }
}
