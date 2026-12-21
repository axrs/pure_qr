import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_qr/pure_qr.dart';
import 'package:test/test.dart';

import 'test_utils.dart';

/// Returns a logo of 32 x 32 pixels: a dark disc on light noise, which a scanner cannot read as modules.
QrImage _logoImage() {
  final random = math.Random(3);
  final data = Uint8List(32 * 32 * 4);
  for (var i = 0; i < 32 * 32; i++) {
    final (x, y) = (i % 32, i ~/ 32);
    final isDark = math.pow(x - 15.5, 2) + math.pow(y - 15.5, 2) < 100 || random.nextDouble() < 0.3;
    data.setAll(i * 4, isDark ? [30, 40, 120, 255] : [240, 230, 220, 255]);
  }
  return QrImage(width: 32, height: 32, data: data, format: .rgba);
}

final _image = _logoImage();

void main() {
  group('encode', () {
    test('raises the error correction until the logo fits', () {
      final logo = QrLogo(image: _image, size: 0.2);
      final symbol = successOf(
        logo.encode(
          text: 'https://example.com',
          opts: const QrOpts(ecc: .low),
        ),
      );

      expect(symbol.ecc.index, greaterThan(ErrorCorrection.low.index));
      expect(logo.whyNotIn(symbol), isNull);
    });

    test('uses a larger version if no level of the smallest version holds the logo', () {
      final logo = QrLogo(image: _image, size: 0.3);
      final small = successOf(
        encodeQR(
          text: 'https://example.com',
          opts: const QrOpts(ecc: .high),
        ),
      );
      final symbol = successOf(logo.encode(text: 'https://example.com'));

      expect(logo.whyNotIn(small), isNotNull);
      expect(symbol.version, greaterThan(small.version));
    });

    test('fails with logoTooLarge if the version is fixed and too small for the logo', () {
      final result = QrLogo(image: _image, size: 0.3).encode(text: 'x', opts: const QrOpts(version: 1));

      expect(result, isA<QrFailure<QrSymbol>>().having((f) => f.reason, 'reason', QrFailureReason.logoTooLarge));
    });

    test('fails with invalidOptions for a size, a margin or an image that is not valid', () {
      for (final logo in [
        const QrLogo(size: 0.5),
        const QrLogo(margin: -1),
        QrLogo(
          image: QrImage(width: 4, height: 4, data: Uint8List(3), format: .rgba),
        ),
      ]) {
        expect(
          logo.encode(text: 'x'),
          isA<QrFailure<QrSymbol>>().having((f) => f.reason, 'r', QrFailureReason.invalidOptions),
        );
      }
    });
  });

  test('the logo does not cover the finder patterns, the timing patterns or the format information', () {
    final logo = QrLogo(image: _image, size: 0.3, margin: 2);
    final symbol = successOf(
      encodeQR(
        text: 'x',
        opts: const QrOpts(version: 1, ecc: .high),
      ),
    );

    expect(logo.whyNotIn(symbol), startsWith('the logo covers a module of the '));
  });

  test('draw fails with logoTooLarge, and QrStyleCheck tells why', () {
    final logo = QrLogo(image: _image, size: 0.3);
    final symbol = successOf(
      encodeQR(
        text: 'https://example.com',
        opts: const QrOpts(ecc: .low),
      ),
    );
    final style = QrStyle(logo: logo);

    expect(style.draw(symbol), isA<QrFailure<QrDrawing>>().having((f) => f.reason, 'r', QrFailureReason.logoTooLarge));
    expect(QrStyleCheck.of(symbol, style).single.issue, QrStyleIssue.logoTooLarge);
  });

  test('the modules under the logo are not drawn, and the logo is in the middle', () {
    final logo = QrLogo(image: _image, size: 0.2, margin: 0);
    final symbol = successOf(logo.encode(text: 'https://example.com/logo'));
    final drawing = successOf(QrStyle(logo: logo).draw(symbol));
    final layer = drawing.logo!;
    final pixels = QrRaster.of(drawing, size: drawing.size.round() * 10);
    final middle = (pixels.width ~/ 2 * pixels.width + pixels.width ~/ 2) * 4;

    expect(layer.x + layer.side / 2, closeTo(drawing.size / 2, 1e-9));
    expect(layer.side, closeTo(0.2 * symbol.size, 1e-9));
    expect(pixels.data.sublist(middle, middle + 4), [30, 40, 120, 255]);
  });

  test('the SVG has the href of the logo, or its pixels as a PNG', () {
    final symbol = successOf(QrLogo(image: _image).encode(text: 'https://example.com'));
    final withHref = successOf(
      QrSvg.render(
        symbol,
        style: QrStyle(
          logo: QrLogo(image: _image, href: 'a.png?x=1&y="2"'),
        ),
      ),
    );
    final withPixels = successOf(
      QrSvg.render(
        symbol,
        style: QrStyle(logo: QrLogo(image: _image)),
      ),
    );

    expect(withHref, contains('<image href="a.png?x=1&amp;y=&quot;2&quot;"'));
    expect(withPixels, contains('<image href="data:image/png;base64,iVBORw0KGgo'));
  });

  group('the decoder reads a code with a logo', () {
    for (final size in [0.1, 0.2, 0.3]) {
      for (final text in ['https://example.com', 'https://example.com/${'path/' * 30}']) {
        test('of size $size and ${text.length} characters', () {
          final logo = QrLogo(image: _image, size: size);
          final symbol = successOf(logo.encode(text: text));
          final style = QrStyle(
            modules: const QrModuleStyle(shape: .dot, size: 0.9),
            logo: logo,
          );
          final pixels = successOf(QrRaster.render(symbol, style: style, size: (symbol.size + 8) * 4));

          expect(successOf(QrDecoder.decode(pixels)).map((r) => r.text), [text]);
        });
      }
    }
  });
}
