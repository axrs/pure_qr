import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_qr/pure_qr.dart';
import 'package:pure_qr/src/block_grid.dart';
import 'package:pure_qr/src/block_measurer.dart';
import 'package:pure_qr/src/enlarger.dart';
import 'package:pure_qr/src/measured_image.dart';
import 'package:pure_qr/src/threshold.dart';
import 'package:test/test.dart';

import 'test_utils.dart';

/// A brightness for each position, with the nearest pixel for a position outside the image.
typedef _Brightness = int Function(int x, int y);

/// Makes [image] sharper, one pixel at a time.
_Brightness _sharpened(QrImage image, {required int width, required int height}) {
  int at(int x, int y) => image.data[y.clamp(0, image.height - 1) * image.width + x.clamp(0, width - 1)];
  int sharpAt(int x, int y) {
    var around = 0;
    for (var v = -1; v <= 1; v++) {
      for (var u = -1; u <= 1; u++) {
        around += at(x + u, y + v) * (2 - u.abs()) * (2 - v.abs());
      }
    }
    return ((48 * at(x, y) - 2 * around) / 16).floor().clamp(0, 255);
  }

  return (x, y) => sharpAt(x.clamp(0, width - 1), y.clamp(0, height - 1));
}

/// Enlarges [image] with the contrast of its blocks.
Bitmap? _enlarge(QrImage image) => enlarge(image, MeasuredImage.of(image, buffers: .new()).contrast);

/// Does the same as [enlarge], one pixel at a time.
Bitmap _enlargedSlowly(QrImage image) {
  final (width, height) = (image.width ~/ 4 * 4, image.height ~/ 4 * 4);
  final sharp = _sharpened(image, width: width, height: height);
  final grid = BlockGrid(width: 2 * width, height: 2 * height);
  final measured = Uint32List.fromList([
    for (var row = 0; row < grid.rows; row++)
      for (var column = 0; column < grid.columns; column++)
        _measured([for (var i = 0; i < 16; i++) sharp(4 * column + i % 4, 4 * row + i ~/ 4)]).bits,
  ]);
  final blocks = Uint32List(grid.length);
  adjustFlatBlocks(.medium, grid, measured, out: blocks);
  final threshold = Threshold(grid: grid, blocks: blocks, colorSpread: 0);
  bool isDark(int x, int y) {
    final cut = threshold.cutOf(column: x ~/ 8, row: y ~/ 8);
    if (cut >= Block(measured[y ~/ 8 * grid.columns + x ~/ 8]).max) return true;
    final (u, v) = (x ~/ 2, y ~/ 2);
    final (farU, farV) = (x.isEven ? u - 1 : u + 1, y.isEven ? v - 1 : v + 1);
    return 9 * sharp(u, v) + 3 * sharp(farU, v) + 3 * sharp(u, farV) + sharp(farU, farV) < 16 * cut + 8;
  }

  final bitmap = Bitmap(width: grid.width, height: grid.height);
  for (var y = 0; y < grid.height; y++) {
    for (var x = 0; x < grid.width; x++) {
      if (isDark(x, y)) bitmap.set(x: x, y: y, v: true);
    }
  }
  return bitmap;
}

Block _measured(List<int> pixels) => .of(
  average: pixels.reduce((a, b) => a + b) >> 4,
  min: pixels.reduce(math.min),
  max: pixels.reduce(math.max),
);

void main() {
  test('the bitmap has two times the width and the height', () {
    final bitmap = _enlarge(imageOf((x, y) => x == 8 && y == 8 ? 0 : 200, width: 64, height: 48));

    expect((bitmap?.width, bitmap?.height), (128, 96));
  });

  test('an image with no contrast gives no bitmap', () {
    expect(_enlarge(imageOf((x, y) => 200 + (x * y) % 8, width: 64, height: 48)), isNull);
  });

  test('the bitmap does not have the last pixels after a multiple of 4', () {
    final bitmap = _enlarge(imageOf((x, y) => x == 8 && y == 8 ? 0 : 200, width: 67, height: 49));

    expect((bitmap?.width, bitmap?.height), (128, 96));
  });

  test('an image with a side of less than 40 pixels gives no bitmap', () {
    expect(_enlarge(imageOf((x, y) => x.isOdd ? 0 : 200, width: 64, height: 39)), isNull);
  });

  test('a dark square is at the same place in the bitmap', () {
    final bitmap = _enlarge(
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
    final bitmap = _enlarge(imageOf(brightnessAt, width: 64, height: 48));

    expect(
      [
        for (final x in [52, 60, 61, 70]) bitmap?.get(x: x, y: 40),
      ],
      [true, false, false, true],
    );
  });

  test('a part with contrast is the same when the other parts of the image have none', () {
    const width = 200;
    const height = 160;
    final random = math.Random(2);
    final image = imageOf(
      (x, y) => x >= 72 && x < 120 && y >= 64 && y < 104 ? 255 * random.nextInt(2) : 200,
      width: width,
      height: height,
    );
    final (fast, slow) = (_enlarge(image), _enlargedSlowly(image));
    // The part, and one block of 8 pixels around it.
    for (var y = 2 * 56; y < 2 * 112; y++) {
      for (var x = 2 * 64; x < 2 * 128; x++) {
        if (fast?.get(x: x, y: y) != slow.get(x: x, y: y)) fail('The pixel ($x, $y) is different');
      }
    }
  });

  final random = math.Random(1);
  final pictures = <String, _Brightness>{
    'noise': (_, _) => random.nextInt(256),
    'black and white noise': (_, _) => random.nextBool() ? 0 : 255,
    'small modules': (x, y) => (x ~/ 3 + y ~/ 3).isOdd ? random.nextInt(30) : 225 + random.nextInt(31),
    'pale noise': (_, _) => 100 + random.nextInt(25),
  };
  for (final MapEntry(key: name, value: brightnessAt) in pictures.entries) {
    for (final (width, height) in [(64, 48), (67, 49)]) {
      test('the bitmap of $name with $width x $height pixels is the same as with one pixel at a time', () {
        final image = imageOf(brightnessAt, width: width, height: height);

        expect(_enlarge(image)?.valueWords, _enlargedSlowly(image).valueWords);
      });
    }
  }
}
