import 'package:pure_qr/pure_qr.dart';
import 'package:pure_qr/src/drawing.dart';
import 'package:test/test.dart';

import 'test_utils.dart';

/// Returns the color of the pixel at ([x], [y]) of an RGBA [image], as 0xAARRGGBB.
int _pixel(QrImage image, int x, int y) {
  final i = (y * image.width + x) * 4;
  final d = image.data;
  return d[i + 3] << 24 | d[i] << 16 | d[i + 1] << 8 | d[i + 2];
}

QrDrawing _drawingOf(void Function(PathBuilder builder) shapes, {QrFill fill = const .solid(0xFF000000)}) {
  final builder = PathBuilder();
  shapes(builder);
  return QrDrawing(
    size: 4,
    background: null,
    layers: [QrLayer(fill: fill, path: builder.build())],
  );
}

const _text = 'https://example.com/raster';

void main() {
  test('a pixel in an area has its color, and a pixel with no paint is transparent', () {
    final image = QrRaster.of(_drawingOf((b) => b.rect(x: 1, y: 1, width: 2, height: 2)), size: 40);

    expect(image.format, ImageFormat.rgba);
    expect((image.width, image.height), (40, 40));
    expect(_pixel(image, 20, 20), 0xFF000000);
    expect(_pixel(image, 2, 2), 0);
  });

  test('a pixel on an edge is partly covered', () {
    final image = QrRaster.of(_drawingOf((b) => b.rect(x: 1.05, y: 1, width: 2, height: 2)), size: 40);

    expect(_pixel(image, 10, 20) >> 24, closeTo(128, 2));
  });

  test('the hole of a ring has no paint', () {
    final ring = _drawingOf(
      (b) => b
        ..circle(cx: 2, cy: 2, r: 2)
        ..circle(cx: 2, cy: 2, r: 1, hole: true),
    );
    final image = QrRaster.of(ring, size: 40);

    expect(_pixel(image, 20, 20), 0);
    expect(_pixel(image, 20, 5), 0xFF000000);
  });

  test('two areas on the same pixels do not add their colors', () {
    final twice = _drawingOf(
      (b) => b
        ..rect(x: 0, y: 0, width: 4, height: 4)
        ..rect(x: 1, y: 1, width: 3, height: 3),
      fill: const .solid(0x80FF0000),
    );

    expect(_pixel(QrRaster.of(twice, size: 8), 4, 4), 0x80FF0000);
  });

  test('the layers go over the background, and a gradient changes along its line', () {
    final drawing = QrDrawing(
      size: 4,
      background: const .solid(0xFFFFFFFF),
      layers: [
        QrLayer(
          fill: const .linear(
            from: (x: 0, y: 0),
            to: (x: 1, y: 0),
            stops: [(offset: 0, color: 0xFFFF0000), (offset: 1, color: 0xFF0000FF)],
          ),
          path: (PathBuilder()..rect(x: 0, y: 1, width: 4, height: 2)).build(),
        ),
      ],
    );
    final image = QrRaster.of(drawing, size: 100);

    expect(_pixel(image, 50, 5), 0xFFFFFFFF);
    // The center of a pixel at the edge is half of a pixel into the gradient.
    expect((_pixel(image, 0, 50) >> 16) & 0xFF, greaterThan(250));
    expect(_pixel(image, 99, 50) & 0xFF, greaterThan(250));
    expect((_pixel(image, 50, 50) >> 16) & 0xFF, closeTo(128, 2));
  });

  test('a size out of 1 to 4096 is a failure', () {
    final symbol = successOf(encodeQR(text: _text));

    expect(QrRaster.render(symbol, size: 0), isA<QrFailure<QrImage>>());
    expect(QrRaster.render(symbol, size: kMaxRasterSize + 1), isA<QrFailure<QrImage>>());
  });

  group('the decoder reads the pixels of each style', () {
    final symbol = successOf(
      encodeQR(
        text: _text,
        opts: const QrOpts(ecc: .quartile),
      ),
    );
    const gradient = QrFill.linear(
      from: (x: 0, y: 0),
      to: (x: 1, y: 1),
      stops: [(offset: 0, color: 0xFF1A73E8), (offset: 1, color: 0xFF7B1FA2)],
    );
    final styles = {
      for (final shape in QrModuleShape.values)
        shape.name: QrStyle(
          modules: QrModuleStyle(shape: shape, size: 0.8, fill: gradient),
        ),
      for (final finder in QrFinderShape.values)
        'finder ${finder.name}': QrStyle(
          finders: QrFinderStyle(ring: finder, center: finder, centerFill: const .solid(0xFFE8710A)),
        ),
    };
    for (final MapEntry(key: name, value: style) in styles.entries) {
      test(name, () {
        final image = successOf(QrRaster.render(symbol, style: style, size: 4 * (symbol.size + 8)));

        expect(successOf(QrDecoder.decode(image)).map((r) => r.text), [_text]);
      });
    }
  });

  test('the decoder reads the dev preset with each size from 2 to 12 pixels for each module', () {
    // A size that is not a whole number put a gap of the old pixel finder on its own column of light pixels.
    for (final text in ['hello', 'https://pub.dev/packages/pure_qr']) {
      final symbol = successOf(encodeQR(text: text));
      final side = symbol.size + 2 * QrStylePresets.dev.quietZone;
      for (var tenths = 20; tenths <= 120; tenths++) {
        final image = successOf(QrRaster.render(symbol, style: QrStylePresets.dev, size: (tenths * side / 10).round()));

        expect(successOf(QrDecoder.decode(image)).map((r) => r.text), [text], reason: '${tenths / 10} pixels');
      }
    }
  });
}
