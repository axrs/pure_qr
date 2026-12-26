import 'package:pure_qr/src/contrast_map.dart';
import 'package:pure_qr/src/measured_image.dart';
import 'package:pure_qr/src/tone.dart';
import 'package:test/test.dart';

import 'test_utils.dart';

/// Returns the contrast of an image with a dark pixel at the position ([x], [y]), and a [noise] on the other pixels.
ContrastMap _mapOf({int x = 84, int y = 44, int noise = 1, int dark = 0}) => MeasuredImage.of(
  imageOf((u, v) => u == x && v == y ? dark : 200 - (u + v) % noise, width: 160, height: 80),
  buffers: .new(),
).contrast;

void main() {
  test('only the blocks near the contrast can have a code', () {
    final map = _mapOf();

    expect(map.isFlat, isFalse);
    for (var row = 0; row < 10; row++) {
      for (var column = 0; column < 20; column++) {
        final distance = [(column - 10).abs(), (row - 5).abs()].reduce((a, b) => a > b ? a : b);
        expect(map.canHaveCode(column: column, row: row), distance <= 1);
        expect(map.isNearCode(column: column, row: row), distance <= 2);
      }
    }
  });

  test('noise has no contrast', () => expect(_mapOf(x: -1, noise: 13).isFlat, isTrue));

  test('the limit is lower in an image with no noise', () {
    expect(_mapOf(dark: 182).isFlat, isFalse);
    expect(_mapOf(dark: 182, noise: 15).isFlat, isTrue);
  });

  test('a shadow gets contrast when it becomes brighter', () {
    MeasuredImage measured(int dark, int light) =>
        .of(imageOf((x, y) => x.isEven ? dark : light, width: 80, height: 80), buffers: .new());

    expect(measured(2, 10).hasContrastWith(brightenPixel), isTrue);
    expect(measured(192, 200).hasContrastWith(brightenPixel), isFalse);
  });
}
