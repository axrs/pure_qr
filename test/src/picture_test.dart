import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_qr/pure_qr.dart';
import 'package:pure_qr/src/drawing.dart' show PathBuilder;
import 'package:test/test.dart';

import 'test_utils.dart';

/// Returns a picture of [width] x [height] pixels: a left half of light yellow and a right half of dark blue.
QrImage _halves({int width = 60, int height = 40}) {
  final data = Uint8List(width * height * 3);
  for (var i = 0; i < width * height; i++) {
    data.setAll(i * 3, i % width < width ~/ 2 ? [250, 240, 120] : [20, 30, 110]);
  }
  return QrImage(width: width, height: height, data: data, format: .rgb);
}

/// Returns the relative luminance of [color], as in WCAG 2.
double _luminance(int color) {
  double channel(int shift) {
    final value = ((color >> shift) & 0xFF) / 255;
    return value <= 0.04045 ? value / 12.92 : math.pow((value + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * channel(16) + 0.7152 * channel(8) + 0.0722 * channel(0);
}

final _symbol = successOf(
  encodeQR(
    text: 'https://example.com/picture',
    opts: const QrOpts(ecc: .medium),
  ),
);

void main() {
  group('QrCellColors', () {
    const cells = QrCellColors(origin: (x: 0.25, y: 0.25), cell: 0.25, columns: 2, colors: [1, 2, 3, 4]);

    test('gives the color of the cell at a position', () {
      expect(cells.colorAt(0.3, 0.3), 1);
      expect(cells.colorAt(0.6, 0.3), 2);
      expect(cells.colorAt(0.3, 0.6), 3);
      expect(cells.colorAt(0.74, 0.74), 4);
    });

    test('is transparent out of the grid', () {
      for (final (x, y) in [(0.1, 0.3), (0.8, 0.3), (0.3, 0.1), (0.3, 0.8)]) {
        expect(cells.colorAt(x, y), 0, reason: '($x, $y)');
      }
    });

    test('is a pattern with one pixel for each cell in SVG', () {
      final drawing = QrDrawing(
        size: 4,
        background: null,
        layers: [QrLayer(fill: cells, path: (PathBuilder()..rect(x: 1, y: 1, width: 2, height: 2)).build())],
      );
      final svg = QrSvg.of(drawing);

      expect(svg, contains('<pattern id="qr'));
      expect(
        svg,
        contains('x="1" y="1" width="2" height="2" preserveAspectRatio="none" style="image-rendering:pixelated"'),
      );
    });
  });

  group('QrPicture', () {
    test('a dark module is at most as light as darkLevel, and a light module at least as light as lightLevel', () {
      final picture = QrPicture(image: _halves());

      for (final color in picture.colorsFor(_symbol, dark: true)) {
        expect(_luminance(color), lessThanOrEqualTo(0.1 + 0.005));
      }
      for (final color in picture.colorsFor(_symbol, dark: false)) {
        expect(_luminance(color), greaterThanOrEqualTo(0.55 - 0.005));
      }
    });

    test('a color that is already in its range does not change', () {
      final colors = QrPicture(image: _halves()).colorsFor(_symbol, dark: false);

      expect(colors.first, 0xFFFAF078);
    });

    test('the middle of a picture that is not square fills the code', () {
      // The left quarter of the picture is dark blue, and the remainder is light yellow. The code shows only the middle
      // 40 x 40 pixels, which are yellow. If the picture became narrower, the left modules would be blue.
      final data = Uint8List(200 * 40 * 3);
      for (var i = 0; i < 200 * 40; i++) {
        data.setAll(i * 3, i % 200 < 50 ? [20, 30, 110] : [250, 240, 120]);
      }
      final picture = QrPicture(
        image: QrImage(width: 200, height: 40, data: data, format: .rgb),
      );

      expect(picture.colorsFor(_symbol, dark: false).toSet(), {0xFFFAF078});
    });

    test('levels in the wrong order, with too little contrast, or a picture with too little data are problems', () {
      for (final picture in [
        QrPicture(image: _halves(), darkLevel: 0.6, lightLevel: 0.5),
        QrPicture(image: _halves(), darkLevel: 0.3, lightLevel: 0.5),
        QrPicture(
          image: QrImage(width: 9, height: 9, data: Uint8List(3), format: .rgb),
        ),
      ]) {
        expect(picture.problem, isNotNull);
        expect(QrStyle(picture: picture).draw(_symbol), isA<QrFailure<QrDrawing>>());
      }
    });
  });

  group('a style with a picture', () {
    test('has a light layer under the modules, and the finder patterns keep their fill', () {
      final drawing = successOf(QrStyle(picture: QrPicture(image: _halves())).draw(_symbol));

      expect(drawing.layers.map((l) => l.fill.runtimeType), [QrCellColors, QrCellColors, QrSolidFill, QrSolidFill]);
    });

    for (final shape in <QrModuleShape>[.square, .dot, .heart, .crayon]) {
      test('with the ${shape.name} shape has no problem, and the decoder reads it', () {
        final style = QrStyle(
          modules: QrModuleStyle(shape: shape),
          picture: QrPicture(image: _halves()),
        );

        expect(QrStyleCheck.of(_symbol, style), isEmpty);
      });
    }
  });
}
