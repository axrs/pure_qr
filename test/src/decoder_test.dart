import 'dart:typed_data';
import 'package:test/test.dart';
import 'package:dart_pmqr/src/bitmap.dart';
import 'package:dart_pmqr/src/decoder.dart';

void main() {
  group('Binarizer', () {
    test('toBitmap should convert a simple RGB image', () {
      // 40x40 image (5x5 blocks of 8x8 pixels)
      final data = Uint8List(40 * 40 * 3);
      // Fill with a pattern: left half dark, right half light
      for (var y = 0; y < 40; y++) {
        for (var x = 0; x < 40; x++) {
          final idx = (y * 40 + x) * 3;
          if (x < 20) {
            data[idx] = data[idx + 1] = data[idx + 2] = 50; // Dark
          } else {
            data[idx] = data[idx + 1] = data[idx + 2] = 200; // Light
          }
        }
      }

      final img = QrImage(width: 40, height: 40, data: data, format: ImageFormat.rgb);
      final bitmap = Binarizer.toBitmap(img);

      expect(bitmap.width, equals(40));
      expect(bitmap.height, equals(40));

      // Check some pixels
      expect(bitmap.get(x: 5, y: 5), isTrue); // Dark pixels become black (true)
      expect(bitmap.get(x: 25, y: 5), isFalse); // Light pixels become white (false)
    });

    test('toBitmap should handle RGBA images with optimized path', () {
      final data = Uint8List(40 * 40 * 4);
      for (var y = 0; y < 40; y++) {
        for (var x = 0; x < 40; x++) {
          final idx = (y * 40 + x) * 4;
          if (x < 20) {
            data[idx] = 50; // R
            data[idx + 1] = 50; // G
            data[idx + 2] = 50; // B
            data[idx + 3] = 255; // A
          } else {
            data[idx] = 200;
            data[idx + 1] = 200;
            data[idx + 2] = 200;
            data[idx + 3] = 255;
          }
        }
      }

      final img = QrImage(width: 40, height: 40, data: data, format: ImageFormat.rgba);
      final bitmap = Binarizer.toBitmap(img);

      expect(bitmap.get(x: 5, y: 5), isTrue);
      expect(bitmap.get(x: 25, y: 5), isFalse);
    });

    test('toBitmap should throw if image is too small', () {
      final data = Uint8List(8 * 8 * 3);
      final img = QrImage(width: 8, height: 8, data: data, format: ImageFormat.rgb);
      expect(() => Binarizer.toBitmap(img), throwsException);
    });

    test('toBitmap should handle misaligned widths', () {
      // 42x42 image (width not multiple of 4)
      final data = Uint8List(42 * 42 * 3);
      data.fillRange(0, data.length, 128);

      final img = QrImage(width: 42, height: 42, data: data, format: ImageFormat.rgb);
      final bitmap = Binarizer.toBitmap(img);
      expect(bitmap.width, equals(42));
    });

    test('toBitmap complex scene triggers various adjustments', () {
      // Create a scene that triggers variance adjustments and chroma adjustments
      final data = Uint8List(80 * 80 * 3);
      for (var y = 0; y < 80; y++) {
        for (var x = 0; x < 80; x++) {
          final idx = (y * 80 + x) * 3;
          // Add some colorfulness to trigger chromaAdj
          data[idx] = (x * 2) % 256;
          data[idx + 1] = (y * 2) % 256;
          data[idx + 2] = ((x + y)) % 256;
        }
      }
      final img = QrImage(width: 80, height: 80, data: data, format: ImageFormat.rgb);
      final bitmap = Binarizer.toBitmap(img);
      expect(bitmap.width, equals(80));
    });
  });
}
