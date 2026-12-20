import 'dart:typed_data';

import 'package:pure_qr/pure_qr.dart';
import 'package:pure_qr/src/alignment.dart';
import 'package:pure_qr/src/binarizer.dart';
import 'package:pure_qr/src/detector.dart';
import 'package:pure_qr/src/finder.dart';
import 'package:pure_qr/src/image_point.dart';
import 'package:pure_qr/src/perspective.dart';
import 'package:test/test.dart';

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

      final img = QrImage(width: 40, height: 40, data: data, format: .rgb);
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

      final img = QrImage(width: 40, height: 40, data: data, format: .rgba);
      final bitmap = Binarizer.toBitmap(img);

      expect(bitmap.get(x: 5, y: 5), isTrue);
      expect(bitmap.get(x: 25, y: 5), isFalse);
    });

    test('toBitmap should throw if image is too small', () {
      final data = Uint8List(8 * 8 * 3);
      final img = QrImage(width: 8, height: 8, data: data, format: .rgb);
      expect(() => Binarizer.toBitmap(img), throwsException);
    });

    test('toBitmap should handle misaligned widths', () {
      // 42x42 image (width not multiple of 4)
      final data = Uint8List(42 * 42 * 3);
      data.fillRange(0, data.length, 128);

      final img = QrImage(width: 42, height: 42, data: data, format: .rgb);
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
          data[idx + 2] = (x + y) % 256;
        }
      }
      final img = QrImage(width: 80, height: 80, data: data, format: .rgb);
      final bitmap = Binarizer.toBitmap(img);
      expect(bitmap.width, equals(80));
    });

    test('toBitmap should handle unaligned RGBA and other formats', () {
      // Unaligned RGBA
      final data = Uint8List(40 * 40 * 4 + 1);
      final view = Uint8List.view(data.buffer, 1, 40 * 40 * 4);
      view.fillRange(0, view.length, 128);
      final img = QrImage(width: 40, height: 40, data: view, format: .rgba);
      final bitmap = Binarizer.toBitmap(img);
      expect(bitmap.width, equals(40));

      // Grayscale
      final data2 = Uint8List(40 * 40);
      data2.fillRange(0, data2.length, 128);
      final img2 = QrImage(width: 40, height: 40, data: data2, format: .grayscale);
      final bitmap2 = Binarizer.toBitmap(img2);
      expect(bitmap2.width, equals(40));
    });

    test('QrDecoderState reuses buffers', () {
      final state = QrDecoderState();
      final data = Uint8List(40 * 40 * 3);
      data.fillRange(0, data.length, 128);
      final img = QrImage(width: 40, height: 40, data: data, format: .rgb);

      final bitmap1 = Binarizer.toBitmap(img, state: state);
      final brightness1 = state.instanceBrightness;
      expect(brightness1.length, greaterThanOrEqualTo(40 * 40));

      final bitmap2 = Binarizer.toBitmap(img, state: state);
      final brightness2 = state.instanceBrightness;

      expect(identical(brightness1, brightness2), isTrue);
      expect(identical(bitmap1, bitmap2), isTrue);

      // Resize
      final dataLarge = Uint8List(80 * 80 * 3);
      final imgLarge = QrImage(width: 80, height: 80, data: dataLarge, format: .rgb);
      final bitmapLarge = Binarizer.toBitmap(imgLarge, state: state);
      final brightnessLarge = state.instanceBrightness;

      expect(brightnessLarge.length, greaterThanOrEqualTo(80 * 80));
      expect(identical(brightness1, brightnessLarge), isFalse);
      expect(identical(bitmap1, bitmapLarge), isTrue);
    });

    test('toBitmap should handle low contrast and various conditions', () {
      final data = Uint8List(80 * 80 * 3);
      // Very low contrast
      data.fillRange(0, data.length, 128);
      for (var i = 0; i < 100; i++) {
        data[i * 3] = 130;
      }

      final img = QrImage(width: 80, height: 80, data: data, format: .rgb);
      final bitmap = Binarizer.toBitmap(img);
      expect(bitmap.width, equals(80));

      // Trigger spotBias and other branches
      final data2 = Uint8List(80 * 80 * 3);
      for (var i = 0; i < data2.length; i++) {
        data2[i] = (i % 10 < 7) ? 50 : 60; // range <= 10
      }
      final img2 = QrImage(width: 80, height: 80, data: data2, format: .rgb);
      Binarizer.toBitmap(img2);
    });
  });

  group('Detector', () {
    test('detect simple QR-like pattern', () {
      // Create a 100x100 bitmap with 3 finder patterns
      final bm = Bitmap(width: 100, height: 100)
        ..rectV(c: (x: 0, y: 0), size: (width: 100, height: 100), v: false); // white background

      void drawFinder(int x, int y) {
        // 7x7 finder pattern
        // Outer black 7x7
        bm
          ..rectV(c: (x: x, y: y), size: (width: 7, height: 7), v: true)
          // Inner white 5x5
          ..rectV(c: (x: x + 1, y: y + 1), size: (width: 5, height: 5), v: false)
          // Center black 3x3
          ..rectV(c: (x: x + 2, y: y + 2), size: (width: 3, height: 3), v: true);
      }

      drawFinder(10, 10); // TL
      drawFinder(80, 10); // TR
      drawFinder(10, 80); // BL

      final result = Detector.detect(bm);
      expect(result.points.length, equals(4)); // tl, tr, br, bl (br is estimated)

      // Points should be approximately at the centers of the 7x7 finders
      // Center of (10,10) is (13.5, 13.5)
      expect(result.points[0].x, closeTo(13.5, 0.5));
      expect(result.points[0].y, closeTo(13.5, 0.5));
    });

    test('findAlignment should find alignment pattern', () {
      final bm = Bitmap(width: 50, height: 50)..rectV(c: (x: 0, y: 0), size: (width: 50, height: 50), v: false);

      // Alignment pattern: 5x5 outer black, 3x3 inner white, 1x1 center black
      void drawAlignment(int x, int y) {
        bm
          ..rectV(c: (x: x, y: y), size: (width: 5, height: 5), v: true)
          ..rectV(c: (x: x + 1, y: y + 1), size: (width: 3, height: 3), v: false)
          ..rectV(c: (x: x + 2, y: y + 2), size: (width: 1, height: 1), v: true);
      }

      drawAlignment(20, 20);

      const est = Pattern(x: 22.5, y: 22.5, moduleSize: 1);
      final result = findAlignment(bm: bm, est: est, allowanceFactor: 10);

      expect(result.x, closeTo(22.0, 0.5));
      expect(result.y, closeTo(22.0, 0.5));
    });

    test('Detector throws when finders are missing', () {
      final bm = Bitmap(width: 100, height: 100);
      expect(() => Detector.detect(bm), throwsException);
    });

    test('Detector handles reflected (negated) QR code', () {
      // Create a 100x100 bitmap with 3 finder patterns, but NEGATED
      final bm = Bitmap(width: 100, height: 100)
        ..rectV(c: (x: 0, y: 0), size: (width: 100, height: 100), v: true); // black background

      void drawFinderNegated(int x, int y) {
        // 7x7 finder pattern negated
        // Outer white 7x7
        bm
          ..rectV(c: (x: x, y: y), size: (width: 7, height: 7), v: false)
          // Inner black 5x5
          ..rectV(c: (x: x + 1, y: y + 1), size: (width: 5, height: 5), v: true)
          // Center white 3x3
          ..rectV(c: (x: x + 2, y: y + 2), size: (width: 3, height: 3), v: false);
      }

      drawFinderNegated(10, 10); // TL
      drawFinderNegated(80, 10); // TR
      drawFinderNegated(10, 80); // BL

      final result = Detector.detect(bm);
      expect(result.points.length, equals(4));
    });

    test('Detector handles flipped cross product', () {
      final bm = Bitmap(width: 100, height: 100)..rectV(c: (x: 0, y: 0), size: (width: 100, height: 100), v: false);

      void drawFinder(int x, int y) {
        bm
          ..rectV(c: (x: x, y: y), size: (width: 7, height: 7), v: true)
          ..rectV(c: (x: x + 1, y: y + 1), size: (width: 5, height: 5), v: false)
          ..rectV(c: (x: x + 2, y: y + 2), size: (width: 3, height: 3), v: true);
      }

      // Normally: TL, TR, BL
      // Flipped: TL, BL, TR
      drawFinder(10, 10); // TL
      drawFinder(10, 80); // TR (actually BL in coordinate space)
      drawFinder(80, 10); // BL (actually TR in coordinate space)

      final result = Detector.detect(bm);
      expect(result.points.length, equals(4));
    });

    test('Detector findFinder handles complex scenarios for coverage', () {
      final bm = Bitmap(width: 200, height: 200)..rectV(c: (x: 0, y: 0), size: (width: 200, height: 200), v: false);

      void drawFinder(int x, int y) {
        bm
          ..rectV(c: (x: x, y: y), size: (width: 7, height: 7), v: true)
          ..rectV(c: (x: x + 1, y: y + 1), size: (width: 5, height: 5), v: false)
          ..rectV(c: (x: x + 2, y: y + 2), size: (width: 3, height: 3), v: true);
      }

      // Draw finders far apart to trigger y-skip logic
      drawFinder(10, 10);
      drawFinder(180, 10);
      drawFinder(10, 180);

      // Add some "noise" finders that are almost right but fail check
      drawFinder(100, 100);
      // Fiddle with it to make it fail check but be found
      bm.set(x: 103, y: 103, v: false);

      final result = findFinder(bm);
      expect(result.$1, isA<Pattern>());
    });

    test('Detector transform static logic should be covered', () {
      // Testing `sampleCode`
      final bm = Bitmap(width: 10, height: 10)..set(x: 5, y: 5, v: true);

      final from = [
        const Pattern(x: 0, y: 0, moduleSize: 1),
        const Pattern(x: 10, y: 0, moduleSize: 1),
        const Pattern(x: 10, y: 10, moduleSize: 1),
        const Pattern(x: 0, y: 10, moduleSize: 1),
      ];
      final to = [(x: 0.0, y: 0.0), (x: 10.0, y: 0.0), (x: 10.0, y: 10.0), (x: 0.0, y: 10.0)];

      final result = sampleCode(bm, size: 10, from: [for (final point in from) centerOf(point)], to: to);
      expect(result.get(x: 5, y: 5), isTrue);
    });
  });

  group('QrDecoder', () {
    test('decode should fail at detection on empty image', () {
      final data = Uint8List(100 * 100 * 3);
      final img = QrImage(width: 100, height: 100, data: data, format: .rgb);
      // It should throw because findFinder won't find anything
      expect(() => QrDecoder.decode(img), throwsA(isA<Exception>()));
    });

    test('decode simple alphanumeric QR', () {
      // 1. Generate a QR code using our own encoder
      const text = 'HELLO WORLD 123';
      final bm = encodeQR(text: text, opts: const QrOpts(mask: 0, border: 0));

      // 2. Decode it back
      final decoded = QrDecoder.decodeBitmap(bm);
      expect(decoded, equals(text));
    });

    test('decode numeric QR', () {
      const text = '0123456789';
      final bm = encodeQR(text: text, opts: const QrOpts(border: 0));
      final decoded = QrDecoder.decodeBitmap(bm);
      expect(decoded, equals(text));
    });

    test('decode byte QR', () {
      const text = r'hello! @#$%';
      final bm = encodeQR(text: text, opts: const QrOpts(border: 0));
      final decoded = QrDecoder.decodeBitmap(bm);
      expect(decoded, equals(text));
    });
    test('decode alphanumeric QR with border', () {
      const text = 'HELLO BORDER';
      // Default border is 2
      final bm = encodeQR(text: text);

      // decodeBitmap should fail if size is not a valid QR size
      // (because encodeQR adds a border)
      expect(() => QrDecoder.decodeBitmap(bm), throwsException);
    });

    test('toBitmap clamps trailing partial block origins', () {
      // 41x41 image triggers trailing blocks in 8x8 grid
      final data = Uint8List(41 * 41 * 3);
      data.fillRange(0, data.length, 128);
      final img = QrImage(width: 41, height: 41, data: data, format: .rgb);
      final bitmap = Binarizer.toBitmap(img);
      expect(bitmap.width, equals(41));
      expect(bitmap.height, equals(41));
    });

    test('QrDecoder decode end-to-end with high version and correction', () {
      final text = 'VERSION 7 TEST' * 5;
      final bm = encodeQR(
        text: text,
        opts: const QrOpts(version: 7, ecc: .high),
      );

      final imgData = Uint8List(bm.width * bm.height * 3);
      for (var y = 0; y < bm.height; y++) {
        for (var x = 0; x < bm.width; x++) {
          final idx = (y * bm.width + x) * 3;
          final color = bm.get(x: x, y: y) ? 0 : 255;
          imgData[idx] = imgData[idx + 1] = imgData[idx + 2] = color;
        }
      }
      final img = QrImage(width: bm.width, height: bm.height, data: imgData, format: .rgb);
      final decoded = QrDecoder.decode(img);
      expect(decoded.text, equals(text));
    });

    test('decode returns bounding box and QR info', () {
      const text = 'BOUNDS TEST';
      const scale = 4;
      const border = 4;
      final bm = encodeQR(
        text: text,
        opts: const QrOpts(version: 2, ecc: .quartile, scale: scale, border: border),
      );
      final imgData = Uint8List(bm.width * bm.height);
      for (var y = 0; y < bm.height; y++) {
        for (var x = 0; x < bm.width; x++) {
          imgData[y * bm.width + x] = bm.get(x: x, y: y) ? 0 : 255;
        }
      }
      final img = QrImage(width: bm.width, height: bm.height, data: imgData, format: .grayscale);

      final result = QrDecoder.decode(img);
      expect(result.text, equals(text));
      expect(result.version, equals(2));
      expect(result.size, equals(25));
      expect(result.ecc, equals(ErrorCorrection.quartile));
      expect(result.mask, inInclusiveRange(0, 7));
      expect(result.moduleSize, closeTo(scale.toDouble(), 1.0));
      expect(result.points, hasLength(4));

      // The code occupies pixels [border*scale, border*scale + 25*scale).
      const offset = border * scale;
      const codePx = 25 * scale;
      final bounds = result.bounds;
      expect(bounds.minX, closeTo(offset, scale));
      expect(bounds.minY, closeTo(offset, scale));
      expect(bounds.maxX, closeTo(offset + codePx, scale));
      expect(bounds.maxY, closeTo(offset + codePx, scale));
      expect(bounds.width, closeTo(codePx, 2 * scale));
      expect(bounds.height, closeTo(codePx, 2 * scale));
      expect(bounds.toString(), contains('QrBounds'));
      expect(result.toString(), contains('QrDecodeResult'));
    });

    test('decodeMulti returns bounds and info for each code', () {
      final a = encodeQR(text: 'Alpha', opts: const QrOpts(scale: 4, border: 4));
      final b = encodeQR(text: 'Beta', opts: const QrOpts(scale: 4, border: 4));
      final w = a.width;
      final h = a.height;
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

      final results = QrDecoder.decodeMulti(image);
      expect(results.map((r) => r.text), unorderedEquals(['Alpha', 'Beta']));
      for (final result in results) {
        expect(result.version, equals(1));
        expect(result.size, equals(21));
        expect(result.points, hasLength(4));
      }
      final alpha = results.firstWhere((r) => r.text == 'Alpha');
      final beta = results.firstWhere((r) => r.text == 'Beta');
      // Alpha sits left of Beta; their bounding boxes must not overlap.
      expect(alpha.bounds.maxX, lessThan(beta.bounds.minX));
    });

    test('QrDecoder parseInfo should handle errors and best matches', () {
      const text = 'TEST';
      // QrDecoder.decodeBitmap expects the exact size of the code, with no border.
      final raw = drawQRBest(
        version: 7,
        ecc: .medium,
        data: encodeBytes(version: 7, ecc: .medium, data: text, type: .byte),
      );

      // Flip a few bits in version info area
      // Version 7 info is at top-right and bottom-left
      // Top-right: x=size-11...size-9, y=0...5
      for (var i = 0; i < 3; i++) {
        raw.set(
          x: raw.width - 9,
          y: i,
          v: !raw.get(x: raw.width - 9, y: i),
        );
      }

      final decoded = QrDecoder.decodeBitmap(raw);
      expect(decoded, equals(text));

      // Too many errors should throw (bestVerScore > 3)
      // Version 7 info is 18 bits. We have two copies.
      // Flipped 3 bits in one copy already.
      for (var i = 0; i < 6; i++) {
        raw
          ..set(
            x: raw.width - 10,
            y: i,
            v: !raw.get(x: raw.width - 10, y: i),
          )
          // Also flip in second copy to be sure
          ..set(
            x: i,
            y: raw.height - 10,
            v: !raw.get(x: i, y: raw.height - 10),
          );
      }
      expect(() => QrDecoder.decodeBitmap(raw), throwsException);
    });

    test('QrDecoder decodeBitmap should fail with invalid size', () {
      final bm = Bitmap(width: 25, height: 25);
      expect(() => QrDecoder.decodeBitmap(bm), throwsException);
    });
  });
}
