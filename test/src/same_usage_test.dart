import 'dart:math' as math;

import 'package:pure_qr/pure_qr.dart';
import 'package:test/test.dart';

import 'test_utils.dart';

void main() {
  group('QrSymbol', () {
    final symbol = successOf(encodeQR(text: 'https://example.com/a-longer-text'));

    test('toImage gives an image that the decoder reads, with a quiet zone of 4 modules', () {
      final image = symbol.toImage(scale: 5);
      expect(
        (image.width, image.height, image.format),
        ((symbol.size + 8) * 5, (symbol.size + 8) * 5, ImageFormat.grayscale),
      );
      expect(successOf(QrDecoder.decode(image)).single.text, 'https://example.com/a-longer-text');
    });

    test('toSvg has one square for each dark module', () {
      final svg = symbol.toSvg(border: 1);
      expect(svg, contains('viewBox="0 0 ${symbol.size + 2} ${symbol.size + 2}"'));
      expect('h1v1h-1z'.allMatches(svg), hasLength(symbol.toBitmap().popcnt()));
      // The first module of the finder pattern is dark.
      expect(svg, contains('M1 1h1v1h-1z'));
    });
  });

  test('CompactQrSymbol.toImage gives an image that the decoder reads', () {
    final symbol = successOf(encodeMicroQr(text: 'LOT-4711'));
    final image = symbol.toImage(border: 4);
    expect(image.width, (symbol.width + 8) * 8);
    expect(successOf(CompactQrDecoder.decode(image)).single.text, 'LOT-4711');
  });

  group('QrDecodeResult.corners', () {
    for (final version in [1, 2, 7]) {
      test('are at the edges of a code of version $version', () {
        const scale = 6;
        final symbol = successOf(
          encodeQR(
            text: 'CORNERS',
            opts: QrOpts(version: version),
          ),
        );
        final result = successOf(QrDecoder.decode(symbol.toImage(scale: scale))).single;
        const near = 4.0 * scale;
        final far = near + symbol.size * scale;
        for (final (i, (x, y)) in [(near, near), (far, near), (far, far), (near, far)].indexed) {
          final corner = result.corners[i];
          expect(math.max((corner.x - x).abs(), (corner.y - y).abs()), lessThan(scale), reason: 'corner $i: $corner');
        }
      });
    }

    test('are the corners of the bounds if the result does not have four points', () {
      const bounds = QrBounds(minX: 10, minY: 20, maxX: 40, maxY: 60);
      const result = QrDecodeResult(
        text: '',
        bounds: bounds,
        points: [],
        version: 1,
        size: 21,
        ecc: ErrorCorrection.low,
        mask: 0,
        moduleSize: 1,
      );
      expect(result.corners, [
        (x: bounds.minX, y: bounds.minY),
        (x: bounds.maxX, y: bounds.minY),
        (x: bounds.maxX, y: bounds.maxY),
        (x: bounds.minX, y: bounds.maxY),
      ]);
    });
  });

  test('stopAtFirst of decode has the effect of the option, and keeps the other options', () {
    final image = successOf(encodeQR(text: 'ONE')).toImage();
    const options = QrDecodeOptions(resultImage: QrResultImageOptions(mode: QrResultImageMode.crop));
    final [result] = successOf(QrDecoder.decode(image, stopAtFirst: true, options: options));
    expect(result.text, 'ONE');
    expect(result.resultImage, isNotNull);
  });
}
