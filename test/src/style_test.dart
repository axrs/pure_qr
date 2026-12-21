import 'package:pure_qr/pure_qr.dart';
import 'package:test/test.dart';

import 'test_utils.dart';

final _symbol = successOf(encodeQR(text: 'https://example.com/style', opts: const QrOpts(version: 3)));

int _subpathsOf(QrPath path) {
  var count = 0;
  path.visit(moveTo: (_, _) => count++, lineTo: (_, _) {}, cubicTo: (_, _, _, _, _, _) {}, close: () {});
  return count;
}

/// Returns the bounds of each subpath of [path], from the end points of its commands.
List<({double left, double top, double right, double bottom})> _boundsOf(QrPath path) {
  final bounds = <({double left, double top, double right, double bottom})>[];
  void add(double x, double y) {
    final last = bounds.removeLast();
    bounds.add((
      left: x < last.left ? x : last.left,
      top: y < last.top ? y : last.top,
      right: x > last.right ? x : last.right,
      bottom: y > last.bottom ? y : last.bottom,
    ));
  }

  path.visit(
    moveTo: (x, y) => bounds.add((left: x, top: y, right: x, bottom: y)),
    lineTo: add,
    cubicTo: (_, _, _, _, x, y) => add(x, y),
    close: () {},
  );
  return bounds;
}

/// Returns the number of dark modules that are not in a finder pattern.
int _darkModules(QrSymbol symbol) {
  var count = 0;
  for (var y = 0; y < symbol.size; y++) {
    for (var x = 0; x < symbol.size; x++) {
      final role = symbol.roleAt(x: x, y: y);
      if (symbol.isDark(x: x, y: y) && role != .finder && role != .separator) count++;
    }
  }
  return count;
}

QrDrawing _drawingOf(QrStyle style, [QrSymbol? symbol]) => successOf(style.draw(symbol ?? _symbol));

void main() {
  test('the default style has a white background, a quiet zone of 4 and three layers', () {
    final drawing = _drawingOf(const QrStyle());

    expect(drawing.size, _symbol.size + 8);
    expect(drawing.background, isA<QrSolidFill>().having((fill) => fill.color, 'color', 0xFFFFFFFF));
    expect(drawing.layers, hasLength(3));
  });

  test('each dark module that is not in a finder pattern has one shape', () {
    for (final shape in <QrModuleShape>[.square, .dot, .rounded, .diamond, .connected, .ripple, .octagon, .confetti]) {
      final drawing = _drawingOf(QrStyle(modules: QrModuleStyle(shape: shape)));

      expect(_subpathsOf(drawing.layers.first.path), _darkModules(_symbol), reason: shape.name);
    }
  });

  test('a bar covers a horizontal line of dark modules', () {
    final drawing = _drawingOf(const QrStyle(modules: QrModuleStyle(shape: .horizontalBars, size: 0.8)));
    final bars = _boundsOf(drawing.layers.first.path);

    expect(bars.length, lessThan(_darkModules(_symbol)));
    for (final bar in bars) {
      expect(bar.bottom - bar.top, closeTo(0.8, 1e-9));
      final modules = bar.right - bar.left + 0.2;
      expect(modules, closeTo(modules.roundToDouble(), 1e-9));
    }
  });

  test('a module joins the dark module next to it, and a module with no dark module next to it is smaller', () {
    final drawing = _drawingOf(const QrStyle(modules: QrModuleStyle(shape: .connected, size: 0.6)));
    final shapes = _boundsOf(drawing.layers.first.path);

    expect(shapes.any((s) => s.right - s.left == 1), isTrue);
    expect(shapes.every((s) => s.right - s.left >= 0.6 - 1e-9 && s.right - s.left <= 1 + 1e-9), isTrue);
  });

  test('a dot has the size of the style, at the center of its module', () {
    final drawing = _drawingOf(const QrStyle(modules: QrModuleStyle(shape: .dot, size: 0.5), quietZone: 0));
    final dot = _boundsOf(drawing.layers.first.path).first;

    expect(dot.right - dot.left, closeTo(0.5, 1e-9));
    expect((dot.left + dot.right) / 2 % 1, closeTo(0.5, 1e-9));
  });

  test('each finder ring has an area and a hole, and the centers are 3 modules wide', () {
    final drawing = _drawingOf(
      const QrStyle(
        quietZone: 2,
        finders: QrFinderStyle(ring: .circle, center: .rounded),
      ),
    );
    final rings = _boundsOf(drawing.layers[1].path);
    final centers = _boundsOf(drawing.layers[2].path);

    expect(rings.map((r) => r.right - r.left), [7, 5, 7, 5, 7, 5]);
    expect(centers.map((c) => (c.left, c.right - c.left)).first, (4.0, 3.0));
  });

  test('the finders use the paint of the modules, and the centers the paint of the rings, if none is given', () {
    const modules = QrFill.solid(0xFF123456);
    const ring = QrFill.solid(0xFF654321);

    final plain = _drawingOf(const QrStyle(modules: QrModuleStyle(fill: modules)));
    final ringed = _drawingOf(const QrStyle(finders: QrFinderStyle(ringFill: ring)));

    expect(plain.layers.map((layer) => layer.fill), [modules, modules, modules]);
    expect(ringed.layers.skip(1).map((layer) => layer.fill), [ring, ring]);
  });

  test('a style with no background has a transparent drawing', () {
    expect(_drawingOf(const QrStyle(background: null)).background, isNull);
  });

  test('a module size outside 0.3 to 1, or a negative quiet zone, is a failure', () {
    for (final style in const [
      QrStyle(modules: QrModuleStyle(size: 0.2)),
      QrStyle(modules: QrModuleStyle(size: 1.1)),
      QrStyle(modules: QrModuleStyle(size: .nan)),
      QrStyle(quietZone: -1),
    ]) {
      expect(
        style.draw(_symbol),
        isA<QrFailure<QrDrawing>>().having((f) => f.reason, 'reason', QrFailureReason.invalidOptions),
      );
      expect(QrSvg.render(_symbol, style: style), isA<QrFailure<String>>());
    }
  });

  test('render gives the SVG text of the drawing', () {
    const style = QrStyle(modules: QrModuleStyle(shape: .dot));

    expect(successOf(QrSvg.render(_symbol, style: style, size: 64)), QrSvg.of(_drawingOf(style), size: 64));
  });

  // A round finder pattern does not cover the corners of its square. The decode tests of `QrRaster` examine the finder
  // patterns.
  test('the center of each module out of the finder patterns has the correct color with each shape', () {
    const pixels = 8;
    for (final shape in QrModuleShape.values) {
      for (final finder in QrFinderShape.values) {
        final style = QrStyle(
          modules: QrModuleStyle(shape: shape),
          finders: QrFinderStyle(ring: finder, center: finder),
        );
        final image = QrRaster.of(_drawingOf(style), size: (_symbol.size + 8) * pixels);
        for (var y = 0; y < _symbol.size; y++) {
          for (var x = 0; x < _symbol.size; x++) {
            if (_symbol.roleAt(x: x, y: y) == .finder) continue;
            final i = (((y + 4) * pixels + pixels ~/ 2) * image.width + (x + 4) * pixels + pixels ~/ 2) * 4;
            final isDark = image.data[i] < 128;

            expect(
              isDark,
              _symbol.isDark(x: x, y: y),
              reason: '${shape.name} ${finder.name} at ($x, $y)',
            );
          }
        }
      }
    }
  });

  test('a crayon code is the same each time, and its strokes go out of the modules', () {
    const style = QrStyle(modules: QrModuleStyle(shape: .crayon));
    final bounds = _boundsOf(_drawingOf(style).layers.first.path);

    expect(QrSvg.of(_drawingOf(style)), QrSvg.of(_drawingOf(style)));
    expect(bounds.where((b) => b.right - b.left > 1), isNotEmpty);
  });

  test('a pixel is 9 squares, a plus is 2 rectangles, and a heart is 3 shapes', () {
    for (final (shape, parts) in <(QrModuleShape, int)>[(.pixel, 9), (.plus, 2), (.heart, 3)]) {
      final drawing = _drawingOf(QrStyle(modules: QrModuleStyle(shape: shape)));

      expect(_subpathsOf(drawing.layers.first.path), parts * _darkModules(_symbol), reason: shape.name);
    }
  });

  test('a pixel or a bead finder has a shape for each module of the ring, and a pixel finder has one center', () {
    for (final finder in <QrFinderShape>[.pixel, .beads]) {
      final drawing = _drawingOf(
        QrStyle(
          finders: QrFinderStyle(ring: finder, center: finder),
        ),
      );

      expect(_subpathsOf(drawing.layers[1].path), 3 * 24, reason: finder.name);
      // A gap between blocks of the center crosses each scan line. Thus a pixel center is one block.
      expect(_subpathsOf(drawing.layers[2].path), finder == .pixel ? 3 : 3 * 9, reason: finder.name);
    }
  });

  test('a finder shape with a hole keeps the ring 1 module wide at the middle of each side', () {
    for (final finder in <QrFinderShape>[.octagon, .flower, .notched]) {
      final rings = _boundsOf(_drawingOf(QrStyle(finders: QrFinderStyle(ring: finder))).layers[1].path);
      final (outer, hole) = (rings[0], rings[1]);

      expect(hole.left - outer.left, closeTo(1, 0.07), reason: finder.name);
      expect(outer.bottom - hole.bottom, closeTo(1, 0.07), reason: finder.name);
    }
  });

  test('a circuit has a pad only at a module with one dark module next to it, or none', () {
    final circuit = _drawingOf(const QrStyle(modules: QrModuleStyle(shape: .circuit)));
    final squares = _drawingOf(const QrStyle(modules: QrModuleStyle(shape: .connected)));

    expect(_subpathsOf(circuit.layers.first.path), lessThan(_subpathsOf(squares.layers.first.path) * 2));
  });
}
