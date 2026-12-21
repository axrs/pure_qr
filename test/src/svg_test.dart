import 'package:pure_qr/pure_qr.dart';
import 'package:pure_qr/src/drawing.dart';
import 'package:test/test.dart';

/// Returns the commands of [path] as text, as in an SVG path.
String _commandsOf(QrPath path) {
  final text = StringBuffer();
  path.visit(
    moveTo: (x, y) => text.write('M$x,$y '),
    lineTo: (x, y) => text.write('L$x,$y '),
    cubicTo: (x1, y1, x2, y2, x, y) => text.write('C$x,$y '),
    close: () => text.write('Z'),
  );
  return text.toString();
}

/// Returns the area of the polygon through the end points of the commands of [path]. It is positive if the path goes
/// clockwise on a screen, where y goes down.
double _signedAreaOf(QrPath path) {
  final points = <(double, double)>[];
  path.visit(
    moveTo: (x, y) => points.add((x, y)),
    lineTo: (x, y) => points.add((x, y)),
    cubicTo: (x1, y1, x2, y2, x, y) => points.add((x, y)),
    close: () {},
  );
  var area = 0.0;
  for (var i = 0; i < points.length; i++) {
    final (x0, y0) = points[i];
    final (x1, y1) = points[(i + 1) % points.length];
    area += x0 * y1 - x1 * y0;
  }
  return area / 2;
}

QrPath _square({bool hole = false}) => (PathBuilder()..rect(x: 0, y: 0, width: 1, height: 1, hole: hole)).build();

void main() {
  group('path', () {
    test('a rectangle with no round corners is four lines', () {
      expect(_commandsOf(_square()), 'M0.0,0.0 L1.0,0.0 L1.0,1.0 L0.0,1.0 Z');
    });

    test('a circle is four cubic curves', () {
      final path = (PathBuilder()..circle(cx: 1, cy: 1, r: 1)).build();

      expect('C'.allMatches(_commandsOf(path)), hasLength(4));
    });

    test('a hole goes in the opposite direction of an area', () {
      expect(_signedAreaOf(_square()), greaterThan(0));
      expect(_signedAreaOf(_square(hole: true)), lessThan(0));
      final circle = (PathBuilder()..circle(cx: 1, cy: 1, r: 1, hole: true)).build();
      expect(_signedAreaOf(circle), lessThan(0));
    });

    test('the radius of a corner is not more than half of the shorter side', () {
      final path = (PathBuilder()..rect(x: 0, y: 0, width: 2, height: 1, corners: (5, 5, 5, 5))).build();

      expect(_commandsOf(path), startsWith('M0.0,0.5 C0.5,0.0 L1.5,0.0 C2.0,0.5'));
    });

    test('a builder with no shape gives an empty path', () {
      expect(PathBuilder().build().isEmpty, isTrue);
    });
  });

  group('svg', () {
    final drawing = QrDrawing(
      size: 3,
      background: const QrFill.solid(0xFFFFFFFF),
      layers: [
        QrLayer(fill: const QrFill.solid(0x80102030), path: _square()),
        QrLayer(
          fill: const QrFill.linear(
            from: (x: 0, y: 0),
            to: (x: 1, y: 0.5),
            stops: [(offset: 0, color: 0xFF000000), (offset: 1, color: 0x00FFFFFF)],
          ),
          path: _square(),
        ),
        QrLayer(
          fill: const QrFill.radial(center: (x: 0.5, y: 0.5), radius: 0.25, stops: [(offset: 0.5, color: 0xFF00FF00)]),
          path: _square(),
        ),
      ],
    );

    test('the view box has the size of the drawing in modules, and the size in pixels', () {
      expect(
        QrSvg.of(drawing, size: 120),
        startsWith('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 3 3" width="120" height="120">'),
      );
    });

    test('a size that is not positive gives no width and no height', () {
      expect(
        QrSvg.of(drawing, size: 0),
        startsWith('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 3 3"><defs>'),
      );
    });

    test('a color that is not opaque has an opacity', () {
      expect(QrSvg.of(drawing), contains('<path fill="#102030" fill-opacity="0.502" d="M0 0L1 0L1 1L0 1Z"/>'));
    });

    test('the background is a rectangle under the layers', () {
      expect(QrSvg.of(drawing), contains('</defs><rect width="3" height="3" fill="#ffffff"/><path'));
    });

    test('each gradient has its own identifier, and its positions are in modules', () {
      final svg = QrSvg.of(drawing);
      final ids = RegExp('id="(qr[0-9a-f]+)"').allMatches(svg).map((m) => m.group(1)).toList();

      expect(svg, contains('gradientUnits="userSpaceOnUse" x1="0" y1="0" x2="3" y2="1.5">'));
      expect(svg, contains('<stop offset="1" stop-color="#ffffff" stop-opacity="0"/>'));
      expect(svg, contains('gradientUnits="userSpaceOnUse" cx="1.5" cy="1.5" r="0.75">'));
      expect(ids, hasLength(2));
      expect(ids.toSet(), hasLength(2));
      expect(svg, contains('fill="url(#${ids.last})"'));
    });

    test('two drawings with different gradients have different identifiers, so that one page can show the two', () {
      QrDrawing drawingWith(QrColor color) => QrDrawing(
        size: 1,
        background: null,
        layers: [
          QrLayer(
            fill: QrFill.linear(
              from: (x: 0, y: 0),
              to: (x: 1, y: 1),
              stops: [(offset: 0, color: color), (offset: 1, color: 0xFF000000)],
            ),
            path: _square(),
          ),
        ],
      );
      String idOf(String svg) => RegExp('id="(qr[0-9a-f]+)"').firstMatch(svg)!.group(1)!;

      expect(idOf(QrSvg.of(drawingWith(0xFF0000FF))), isNot(idOf(QrSvg.of(drawingWith(0xFFFF0000)))));
      expect(idOf(QrSvg.of(drawingWith(0xFF0000FF))), idOf(QrSvg.of(drawingWith(0xFF0000FF))));
    });

    test('a drawing with no background and no gradient has no rectangle and no definitions', () {
      final plain = QrDrawing(
        size: 1,
        background: null,
        layers: [QrLayer(fill: const QrFill.solid(0xFF000000), path: _square())],
      );

      expect(
        QrSvg.of(plain, size: 10),
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1 1" width="10" height="10">'
        '<path fill="#000000" d="M0 0L1 0L1 1L0 1Z"/></svg>',
      );
    });
  });
}
