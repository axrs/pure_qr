import 'dart:math' as math;

import 'package:pure_qr/pure_qr.dart';
import 'package:test/test.dart';

/// Returns a bitmap with random pixels: dark, light or not defined.
Bitmap _random({required int width, required int height}) {
  final random = math.Random(width * height);
  return Bitmap(
    width: width,
    height: height,
    data: [
      for (var y = 0; y < height; y++)
        [
          for (var x = 0; x < width; x++) const [true, false, null][random.nextInt(3)],
        ],
    ],
  );
}

void main() {
  for (final (width, height) in [(1, 1), (21, 21), (32, 32), (33, 64), (70, 5), (177, 177)]) {
    test('transpose moves each pixel of a bitmap of $width x $height', () {
      final bitmap = _random(width: width, height: height);
      final rows = '$bitmap'.trimRight().split('\n');
      final columns = [for (var x = 0; x < width; x++) rows.map((row) => row.padRight(width)[x]).join()];

      expect('${bitmap.transpose()}'.split('\n').take(width), columns);
    });
  }
}
