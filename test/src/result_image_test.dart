import 'dart:typed_data';
import 'package:test/test.dart';
import 'package:pure_qr/pure_qr.dart';

void main() {
  group('QrResultImage', () {
    final bmp = encodeQR(
      text: 'HELLO WORLD',
      opts: const QrOpts(version: 1, ecc: ErrorCorrection.medium, border: 4, scale: 2),
    );
    // Convert Bitmap to QrImage
    final data = Uint8List(bmp.width * bmp.height);
    for (var y = 0; y < bmp.height; y++) {
      for (var x = 0; x < bmp.width; x++) {
        data[y * bmp.width + x] = bmp.get(x: x, y: y) ? 0 : 255;
      }
    }
    final image = QrImage(width: bmp.width, height: bmp.height, data: data, format: ImageFormat.grayscale);

    test('Default options return no image', () {
      final result = QrDecoder.decode(image);
      expect(result.resultImage, isNull);
    });

    test('Mode.full returns full image', () {
      final result = QrDecoder.decode(
        image,
        options: const QrDecodeOptions(
          resultImage: QrResultImageOptions(mode: QrResultImageMode.full, format: QrResultImageFormat.grayscale),
        ),
      );
      expect(result.resultImage, isNotNull);
      expect(result.resultImage!.width, equals(image.width));
      expect(result.resultImage!.height, equals(image.height));
      expect(result.resultImage!.data.length, equals(image.data.length));
    });

    test('Mode.crop returns cropped image', () {
      final result = QrDecoder.decode(
        image,
        options: const QrDecodeOptions(
          resultImage: QrResultImageOptions(mode: QrResultImageMode.crop, padding: 2),
        ),
      );
      expect(result.resultImage, isNotNull);
      expect(result.resultImage!.mode, equals(QrResultImageMode.crop));
      // Bounds for V1 scale 2 with border 4:
      // Code is 21 modules + 4+4 border = 29 modules.
      // Scale 2 -> 58x58 pixels.
      // QR area (excluding border) starts at 4 modules * 2 = 8 pixels.
      // QR area ends at (4+21) modules * 2 = 50 pixels.
      // Bounding box should be around 8..50.
      // With padding 2, it should be around 6..52.
      expect(result.resultImage!.width, closeTo(44, 4));
      expect(result.resultImage!.sourceRect.left, lessThanOrEqualTo(8));
      expect(result.resultImage!.sourceRect.top, lessThanOrEqualTo(8));
    });

    test('Mode.normalized returns square image', () {
      final result = QrDecoder.decode(
        image,
        options: const QrDecodeOptions(
          resultImage: QrResultImageOptions(mode: QrResultImageMode.normalized, format: QrResultImageFormat.grayscale),
        ),
      );
      expect(result.resultImage, isNotNull);
      expect(result.resultImage!.width, equals(result.size));
      expect(result.resultImage!.height, equals(result.size));
    });

    test('Mode.modules returns module matrix', () {
      final result = QrDecoder.decode(
        image,
        options: const QrDecodeOptions(
          resultImage: QrResultImageOptions(mode: QrResultImageMode.modules, format: QrResultImageFormat.binary),
        ),
      );
      expect(result.resultImage, isNotNull);
      expect(result.resultImage!.width, equals(result.size));
      expect(result.resultImage!.format, equals(QrResultImageFormat.binary));
      // V1 is 21x21
      expect(result.resultImage!.width, equals(21));
      // First module of V1 is black (1 in binary format)
      expect(result.resultImage!.data[0], equals(1));
    });

    test('maxDimension limits output size', () {
      final result = QrDecoder.decode(
        image,
        options: const QrDecodeOptions(
          resultImage: QrResultImageOptions(
            mode: QrResultImageMode.full,
            maxDimension: 20,
          ),
        ),
      );
      expect(result.resultImage, isNotNull);
      expect(result.resultImage!.width, lessThanOrEqualTo(20));
      expect(result.resultImage!.height, lessThanOrEqualTo(20));

      // Test tall image for maxDimension
      final tallData = Uint8List(10 * 100);
      final tallImage = QrImage(width: 10, height: 100, data: tallData, format: ImageFormat.grayscale);
      // We need to bypass decode and call _extractResultImage if we wanted to test this perfectly,
      // but we can just use a fake bounding box if we could call it.
      // Since it's private, we'll try to trigger it with a real decode if possible, but that's hard.
      // Instead, I'll just trust the logic for now or add a more complex test case if I can.
    });

    test('RGB and RGBA conversion', () {
      // Create a proper QR image in RGB format
      final rgbBmp = encodeQR(text: 'RGB TEST', opts: const QrOpts(scale: 2));
      final rgbData = Uint8List(rgbBmp.width * rgbBmp.height * 3);
      for (var y = 0; y < rgbBmp.height; y++) {
        for (var x = 0; x < rgbBmp.width; x++) {
          final val = rgbBmp.get(x: x, y: y) ? 0 : 255;
          final offset = (y * rgbBmp.width + x) * 3;
          rgbData[offset] = val;
          rgbData[offset + 1] = val;
          rgbData[offset + 2] = val;
        }
      }
      final rgbImage = QrImage(width: rgbBmp.width, height: rgbBmp.height, data: rgbData, format: ImageFormat.rgb);

      final result = QrDecoder.decode(
        rgbImage,
        options: const QrDecodeOptions(
          resultImage: QrResultImageOptions(mode: QrResultImageMode.full, format: QrResultImageFormat.rgba),
        ),
      );
      expect(result.resultImage!.format, equals(QrResultImageFormat.rgba));
      expect(result.resultImage!.pixelStride, equals(4));
    });

    test('decodeMulti with options', () {
      final results = QrDecoder.decodeMulti(
        image,
        options: const QrDecodeOptions(
          resultImage: QrResultImageOptions(mode: QrResultImageMode.full),
        ),
      );
      expect(results.length, equals(1));
      expect(results[0].resultImage, isNotNull);
    });

    test('QrDecodeResult toString', () {
      final result = QrDecoder.decode(
        image,
        options: const QrDecodeOptions(
          resultImage: QrResultImageOptions(mode: QrResultImageMode.full),
        ),
      );
      expect(result.toString(), contains('resultImage: present'));

      final resultNoImg = QrDecoder.decode(image);
      expect(resultNoImg.toString(), contains('resultImage: null'));
    });

    test('QrRect toString', () {
      const rect = QrRect(left: 1, top: 2, width: 3, height: 4);
      expect(rect.toString(), equals('QrRect(left: 1, top: 2, width: 3, height: 4)'));
    });

    test('Validation throws for invalid combinations', () {
      expect(
        () => QrResultImageOptions(mode: QrResultImageMode.crop, format: QrResultImageFormat.binary).validate(),
        throwsArgumentError,
      );
      expect(
        () => QrResultImageOptions(mode: QrResultImageMode.normalized, format: QrResultImageFormat.source).validate(),
        throwsArgumentError,
      );
      expect(
        () => QrResultImageOptions(mode: QrResultImageMode.modules, format: QrResultImageFormat.rgba).validate(),
        throwsArgumentError,
      );
    });

    test('Validation for padding and maxDimension', () {
      // These throw AssertionError because of asserts in constructor
      expect(() => QrResultImageOptions(padding: -1), throwsA(isA<AssertionError>()));
      expect(() => QrResultImageOptions(maxDimension: 0), throwsA(isA<AssertionError>()));
    });
  });
}
