import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_qr/pure_qr.dart';
import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/image_point.dart';
import 'package:pure_qr/src/pyramid.dart';
import 'package:test/test.dart';

import 'test_utils.dart';

const _text = 'SCANNER';

/// Returns a photo of [code] with a side of [side] pixels. The function [locate] gives the module for a pixel. The
/// position of a pixel is from -0.5 to 0.5.
QrImage _photoOf(
  Bitmap code, {
  required ImagePoint Function(ImagePoint position) locate,
  int side = 400,
  int dark = 20,
  int light = 230,
}) {
  int brightnessAt(int x, int y) {
    final module = locate((x: x / side - 0.5, y: y / side - 0.5));
    final column = module.x.floor();
    final row = module.y.floor();
    return code.isInside(x: column, y: row) && code.get(x: column, y: row) ? dark : light;
  }

  final data = Uint8List.fromList([
    for (var y = 0; y < side; y++)
      for (var x = 0; x < side; x++) brightnessAt(x, y),
  ]);
  return QrImage(width: side, height: side, data: data, format: .grayscale);
}

/// Returns the function for a code of [modules] modules that fills the image, with no distortion.
ImagePoint Function(ImagePoint) _flat(int modules) =>
    (position) => (x: (position.x + 0.5) * modules, y: (position.y + 0.5) * modules);

/// Returns the function for a camera that looks from the side. A larger [tilt] gives more perspective.
ImagePoint Function(ImagePoint) _tilted(int modules, {required double stretch, required double tilt}) => (position) {
  final depth = 1 + tilt * position.x;
  return (x: (position.x * stretch / depth + 0.5) * modules, y: (position.y * 1.2 / depth + 0.5) * modules);
};

/// Returns the function for paper with a bend. The middle of the code is [bend] modules too low.
ImagePoint Function(ImagePoint) _bent(int modules, {required double bend}) =>
    (position) => (
      x: (position.x + 0.5) * modules,
      y: (position.y + 0.5) * modules - bend * math.cos(math.pi * position.x),
    );

/// Returns a copy of [image] in which each pixel is the average of the pixels up to [radius] pixels away.
QrImage _blurred(QrImage image, {required int radius}) {
  int averageAt(int x, int y) {
    final values = [
      for (var v = math.max(0, y - radius); v <= math.min(image.height - 1, y + radius); v++)
        for (var u = math.max(0, x - radius); u <= math.min(image.width - 1, x + radius); u++)
          image.data[v * image.width + u],
    ];
    return values.reduce((a, b) => a + b) ~/ values.length;
  }

  return imageOf(averageAt, width: image.width, height: image.height);
}

/// Returns a copy of [code] with light modules in place of the finder pattern at [corner]. The border has 4 modules.
Bitmap _withoutFinder(Bitmap code, BitmapPoint corner) =>
    Bitmap.fromString('$code')..rectV(c: (x: corner.x + 4, y: corner.y + 4), size: (width: 7, height: 7), v: false);

void main() {
  final code = encodeQR(text: _text, opts: const QrOpts(version: 1, border: 4));
  final modules = code.width;

  List<String> read(QrImage image) => [for (final result in QrDecoder.decodeMulti(image)) result.text];

  test('reads a code with modules of 50 pixels', () {
    final image = _photoOf(code, locate: _flat(modules), side: 50 * modules);

    expect(read(image), [_text]);
  });

  test('gives the position of a large code in the pixels of the image', () {
    final image = _photoOf(code, locate: _flat(modules), side: 50 * modules);

    final result = QrDecoder.decodeMulti(image).single;

    expect(result.moduleSize, closeTo(50, 1));
    expect(result.bounds.minX, closeTo(200, 20));
    expect(result.bounds.maxY, closeTo(1250, 20));
  });

  test('reads a code whose modules are two times higher than wide', () {
    final image = _photoOf(code, locate: _tilted(modules, stretch: 2.4, tilt: 0));

    expect(read(image), [_text]);
  });

  test('reads a code without an alignment pattern in perspective', () {
    final image = _photoOf(code, locate: _tilted(modules, stretch: 1.5, tilt: 0.45));

    expect(read(image), [_text]);
  });

  test('reads a code in strong perspective', () {
    final image = _photoOf(code, locate: _tilted(modules, stretch: 1.6, tilt: 0.9));

    expect(read(image), [_text]);
  });

  test('reads a small code on paper with a bend of 3 modules', () {
    final image = _photoOf(code, locate: _bent(modules, bend: 3));

    expect(read(image), [_text]);
  });

  for (final (name, corner) in [
    ('top left', (x: 0, y: 0)),
    ('top right', (x: 14, y: 0)),
    ('bottom left', (x: 0, y: 14)),
  ]) {
    test('reads a code with no $name finder pattern', () {
      final image = _photoOf(_withoutFinder(code, corner), locate: _flat(modules));

      expect(read(image), [_text]);
    });
  }

  test('reads a code with one color in place of two finder patterns as no code', () {
    final covered = _withoutFinder(_withoutFinder(code, (x: 0, y: 0)), (x: 14, y: 0));

    expect(read(_photoOf(covered, locate: _flat(modules))), isEmpty);
  });

  test('reads a code of the version 40 on paper with a bend of 3 modules', () {
    final large = encodeQR(
      text: _text,
      opts: const QrOpts(version: 40, ecc: .low, border: 6),
    );
    final image = _photoOf(large, locate: _bent(large.width, bend: 3), side: 4 * large.width);

    expect(read(image), [_text]);
  });

  test('reads a code with a blur that is larger than its modules', () {
    // A module has 3.4 pixels, and each pixel is the average of 5 x 5 pixels.
    final image = _blurred(_photoOf(code, locate: _flat(modules), side: 100), radius: 2);

    expect(read(image), [_text]);
  });

  test('reads a dark code next to a bright light', () {
    final image = _photoOf(code, locate: _flat(modules), side: 203, dark: 4, light: 24);
    for (var y = 0; y < image.height; y++) {
      image.data.fillRange(y * image.width, y * image.width + 16, 255);
    }

    expect(read(image), [_text]);
  });

  test('reads a code with a contrast of 15', () {
    final image = _photoOf(code, locate: _flat(modules), dark: 60, light: 75);

    expect(read(image), [_text]);
  });

  test('reads a light code on a dark background', () {
    final image = _photoOf(code, locate: _flat(modules), dark: 230, light: 20);

    expect(read(image), [_text]);
  });

  test('reads each code of a grid one time', () {
    final texts = [for (var i = 0; i < 12; i++) 'CODE $i'];

    final results = QrDecoder.decodeMulti(imageOfCodes(texts), options: const QrDecodeOptions(uniqueOnly: false));

    expect(results.map((result) => result.text), unorderedEquals(texts));
  });

  test('a pyramid has smaller copies until a side is less than 160 pixels', () {
    final image = QrImage(width: 700, height: 321, data: Uint8List(700 * 321), format: .grayscale);

    final sizes = [for (final (:image, :scale) in pyramidOf(image)) (image.width, image.height, scale)];

    expect(sizes, [(700, 321, 1), (350, 160, 2), (175, 80, 4)]);
  });

  test('a pixel of a smaller copy is the average of 4 pixels', () {
    final image = QrImage(width: 2, height: 2, data: .fromList([0, 10, 20, 50]), format: .grayscale);

    expect(halve(image).data, [20]);
  });

  test('a noisy image with no code gives an empty list', () {
    final random = math.Random(1);
    final data = Uint8List.fromList([for (var i = 0; i < 200 * 200; i++) random.nextInt(256)]);

    expect(read(QrImage(width: 200, height: 200, data: data, format: .grayscale)), isEmpty);
  });
}
