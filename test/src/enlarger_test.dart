import 'package:pure_qr/src/enlarger.dart';
import 'package:test/test.dart';

import 'test_utils.dart';

void main() {
  test('the bitmap has two times the width and the height', () {
    final bitmap = enlarge(imageOf((x, y) => 200, width: 64, height: 48));

    expect((bitmap?.width, bitmap?.height), (128, 96));
    expect(bitmap?.popcnt(), 0);
  });

  test('the bitmap does not have the last pixels after a multiple of 4', () {
    final bitmap = enlarge(imageOf((x, y) => 200, width: 67, height: 49));

    expect((bitmap?.width, bitmap?.height), (128, 96));
  });

  test('an image with a side of less than 40 pixels gives no bitmap', () {
    expect(enlarge(imageOf((x, y) => 200, width: 64, height: 39)), isNull);
  });

  test('a dark square is at the same place in the bitmap', () {
    final bitmap = enlarge(
      imageOf((x, y) => x >= 20 && x < 30 && y >= 12 && y < 22 ? 20 : 220, width: 64, height: 48),
    );

    final expected = blankBitmap(128)..rectV(c: (x: 40, y: 24), size: (width: 20, height: 20), v: true);
    final dark = [
      for (var y = 0; y < 96; y++)
        for (var x = 0; x < 128; x++)
          if (bitmap?.get(x: x, y: y) != expected.get(x: x, y: y)) (x, y),
    ];
    // The corners of the square can be round.
    expect(dark, hasLength(lessThanOrEqualTo(4)));
  });

  test('a light line of one pixel between two dark areas stays light', () {
    int brightnessAt(int x, int _) => switch (x) {
      29 || 31 => 70,
      30 => 110,
      >= 20 && < 41 => 20,
      _ => 220,
    };
    final bitmap = enlarge(imageOf(brightnessAt, width: 64, height: 48));

    expect(
      [
        for (final x in [52, 60, 61, 70]) bitmap?.get(x: x, y: 40),
      ],
      [true, false, false, true],
    );
  });
}
