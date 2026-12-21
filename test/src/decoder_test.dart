import 'dart:typed_data';

import 'package:pure_qr/pure_qr.dart';
import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/painter.dart';
import 'package:pure_qr/src/rs.dart';
import 'package:test/test.dart';

import 'test_utils.dart';

/// Changes the color of each module of [code] at the [positions].
void _flip(Bitmap code, Iterable<BitmapPoint> positions) {
  for (final (:x, :y) in positions) {
    code.set(
      x: x,
      y: y,
      v: !code.get(x: x, y: y),
    );
  }
}

Bitmap _version7(String text) => encodeQR(
  text: text,
  opts: const QrOpts(version: 7, ecc: .medium, border: 0),
);

void main() {
  const texts = {'numeric': '0123456789', 'alphanumeric': 'HELLO WORLD 123', 'byte': r'hello! @#$%'};
  for (final MapEntry(key: encoding, value: text) in texts.entries) {
    test('decodeBitmap reads a $encoding text', () {
      final code = encodeQR(text: text, opts: const QrOpts(border: 0));

      expect(QrDecoder.decodeBitmap(code), text);
    });
  }

  test('decodeBitmap throws an Exception for a code with a border', () {
    expect(() => QrDecoder.decodeBitmap(encodeQR(text: 'HELLO BORDER')), throwsException);
  });

  test('decodeBitmap throws an Exception for a bitmap with no code', () {
    expect(() => QrDecoder.decodeBitmap(Bitmap(width: 25, height: 25)), throwsException);
  });

  test('decodeBitmap throws an Exception for a code whose code words are all 0', () {
    final code = drawTemplate(version: 1, ecc: .low, maskIdx: 0);
    zigzag(
      tpl: drawTemplate(version: 1, ecc: .low, maskIdx: 0),
      maskIdx: 0,
      fn: (x, y, isInverted) => code.set(x: x, y: y, v: isInverted),
    );

    expect(
      () => QrDecoder.decodeBitmap(code),
      throwsA(isA<Exception>().having((error) => '$error', 'message', contains('no data'))),
    );
  });

  test('decodeBitmap throws an Exception for a code that starts with an unknown mode', () {
    final data = Uint8List(16)..[0] = 0xD0;
    final words = Uint8List.fromList([...data, ...const Rs(eccWords: 10).encode(data)]);
    final code = drawQR(version: 1, ecc: .medium, data: words, maskIdx: 0);

    expect(
      () => QrDecoder.decodeBitmap(code),
      throwsA(isA<Exception>().having((error) => '$error', 'message', contains('Unknown mode'))),
    );
  });

  test('decodeBitmap reads a code with no text', () {
    expect(QrDecoder.decodeBitmap(encodeQR(text: '', opts: const QrOpts(border: 0))), isEmpty);
  });

  test('decodeBitmap reads a code with 3 errors in one copy of the version information', () {
    final code = _version7('TEST');
    _flip(code, [for (var y = 0; y < 3; y++) (x: code.width - 9, y: y)]);

    expect(QrDecoder.decodeBitmap(code), 'TEST');
  });

  test('decodeBitmap throws an Exception if the two copies of the version information have 6 errors', () {
    final code = _version7('TEST');
    final far = code.width - 10;
    _flip(code, [
      for (var i = 0; i < 6; i++) ...[(x: far, y: i), (x: i, y: far)],
    ]);

    expect(() => QrDecoder.decodeBitmap(code), throwsException);
  });

  test('decode throws an Exception for an image with no code', () {
    final image = imageOf((_, _) => 0, width: 100, height: 100, format: .rgb);

    expect(() => QrDecoder.decode(image), throwsException);
  });

  test('decode reads a code of version 7 from an RGB image', () {
    final text = 'VERSION 7 TEST' * 5;
    final code = encodeQR(
      text: text,
      opts: const QrOpts(version: 7, ecc: .high),
    );

    expect(QrDecoder.decode(imageOfBitmap(code, format: .rgb)).text, text);
  });

  group('the result of decode', () {
    const scale = 4;
    late QrDecodeResult result;

    setUp(() {
      const opts = QrOpts(version: 2, ecc: .quartile, mask: 5, scale: scale, border: 4);
      result = QrDecoder.decode(imageOfBitmap(encodeQR(text: 'BOUNDS TEST', opts: opts)));
    });

    test('has the properties of the code', () {
      expect((result.version, result.size, result.ecc, result.mask), (2, 25, ErrorCorrection.quartile, 5));
      expect(result.moduleSize, closeTo(scale, 1));
    });

    test('has the bounds of the code without its border', () {
      final QrBounds(:minX, :minY, :maxX, :maxY) = result.bounds;

      expect([minX, minY], everyElement(closeTo(4 * scale, scale)));
      expect([maxX, maxY], everyElement(closeTo((4 + 25) * scale, scale)));
    });

    test('has a description with its bounds', () {
      expect('$result', allOf(contains('QrDecodeResult'), contains('QrBounds')));
    });
  });

  test('decodeMulti gives each code its own bounds', () {
    final results = QrDecoder.decodeMulti(imageOfCodes(['Alpha', 'Beta']));
    final bounds = {for (final result in results) result.text: result.bounds};

    expect(bounds.keys, unorderedEquals(['Alpha', 'Beta']));
    expect(bounds['Alpha']!.maxX, lessThan(bounds['Beta']!.minX));
  });
}
