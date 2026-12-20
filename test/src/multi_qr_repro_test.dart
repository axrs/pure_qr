import 'dart:io';

import 'package:pure_qr/pure_qr.dart';
import 'package:test/test.dart';

import 'test_utils.dart';

void main() {
  group('Multi QR Detection', () {
    final multiQrImages = {
      'multi_qr_2_horizontal.png': ['QR Code 1', 'QR Code 2'],
      'multi_qr_3_vertical.png': ['Code A', 'Code B', 'Code C'],
      'multi_qr_4_grid.png': ['Top Left', 'Top Right', 'Bottom Left', 'Bottom Right'],
      'multi_qr_2_small_4k.png': ['Small A', 'Small B'],
      'multi_qr_3_noise.png': ['Noise A', 'Noise B', 'Noise C'],
    };

    for (final entry in multiQrImages.entries) {
      test('${entry.key} should resolve all ${entry.value.length} codes', () {
        final file = File('yomu/fixtures/qr_images/${entry.key}');
        if (!file.existsSync()) {
          markTestSkipped('File not found: ${entry.key}');
          return;
        }
        final qrImage = readPNG(file.path);
        final results = QrDecoder.decodeMulti(qrImage);
        expect(results.map((r) => r.text), unorderedEquals(entry.value));
      });
    }

    test('decodeMulti decodes a single QR code image', () {
      final file = File('yomu/fixtures/qr_images/alphanumeric_hello.png');
      if (!file.existsSync()) {
        markTestSkipped('File not found: alphanumeric_hello.png');
        return;
      }
      final qrImage = readPNG(file.path);
      final results = QrDecoder.decodeMulti(qrImage);
      expect(results, hasLength(1));
    });

    test('decodeMulti returns an empty list for a blank image', () {
      expect(QrDecoder.decodeMulti(imageOf((_, _) => 255, width: 64, height: 64)), isEmpty);
    });

    test('decodeMulti gives two codes with the same text one time', () {
      expect(QrDecoder.decodeMulti(imageOfCodes(['dup', 'dup'])).map((result) => result.text), ['dup']);
    });

    test('decodeMulti reads light codes on a dark background', () {
      final code = encodeQR(text: 'Inverted', opts: const QrOpts(scale: 4, border: 4));

      expect(QrDecoder.decodeMulti(imageOfBitmap(code.negated())).map((result) => result.text), ['Inverted']);
    });
  });
}
