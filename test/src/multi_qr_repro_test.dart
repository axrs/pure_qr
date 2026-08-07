import 'dart:io';
import 'dart:typed_data';

import 'package:dart_pmqr/dart_pmqr.dart';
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
      final blank = QrImage(
        width: 64,
        height: 64,
        data: Uint8List.fromList(List.filled(64 * 64, 255)),
        format: .grayscale,
      );
      expect(QrDecoder.decodeMulti(blank), isEmpty);
    });

    test('decodeMulti deduplicates identical payloads', () {
      final bitmap = encodeQR(text: 'dup', opts: const QrOpts(scale: 4, border: 4));
      final w = bitmap.width;
      final h = bitmap.height;
      // Compose two copies of the same code side by side with a gap.
      const gap = 40;
      final width = w * 2 + gap;
      final data = Uint8List.fromList(List.filled(width * h, 255));
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          final v = bitmap.get(x: x, y: y) ? 0 : 255;
          data[y * width + x] = v;
          data[y * width + (w + gap + x)] = v;
        }
      }
      final image = QrImage(width: width, height: h, data: data, format: .grayscale);
      expect(QrDecoder.decodeMulti(image).map((r) => r.text), ['dup']);
    });

    test('decodeMulti decodes two distinct generated codes', () {
      final a = encodeQR(text: 'Alpha', opts: const QrOpts(scale: 4, border: 4));
      final b = encodeQR(text: 'Beta', opts: const QrOpts(scale: 4, border: 4));
      final w = a.width;
      final h = a.height;
      expect(b.width, w, reason: 'Fixture codes should match in size');
      const gap = 40;
      final width = w * 2 + gap;
      final data = Uint8List.fromList(List.filled(width * h, 255));
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          data[y * width + x] = a.get(x: x, y: y) ? 0 : 255;
          data[y * width + (w + gap + x)] = b.get(x: x, y: y) ? 0 : 255;
        }
      }
      final image = QrImage(width: width, height: h, data: data, format: .grayscale);
      expect(QrDecoder.decodeMulti(image).map((r) => r.text), unorderedEquals(['Alpha', 'Beta']));
    });

    test('decodeMulti decodes inverted (reflectance reversed) codes', () {
      final a = encodeQR(text: 'Inverted', opts: const QrOpts(scale: 4, border: 4));
      final w = a.width;
      final h = a.height;
      final data = Uint8List.fromList(List.filled(w * h, 0));
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          data[y * w + x] = a.get(x: x, y: y) ? 255 : 0;
        }
      }
      final image = QrImage(width: w, height: h, data: data, format: .grayscale);
      expect(QrDecoder.decodeMulti(image).map((r) => r.text), ['Inverted']);
    });
  });
}
