import 'package:pure_qr/src/christmas_shapes.dart';
import 'package:pure_qr/src/drawing.dart';
import 'package:pure_qr/src/easter_shapes.dart';
import 'package:pure_qr/src/halloween_shapes.dart';
import 'package:pure_qr/src/module_cells.dart';
import 'package:pure_qr/src/shape_parts.dart';
import 'package:pure_qr/src/shape_paths.dart';
import 'package:pure_qr/src/shapes.dart';
import 'package:pure_qr/src/themed_shapes.dart';

/// The drawing of the ring and of the center for each shape.
final finderDrawers = <QrFinderShape, FinderDrawers>{
  .square: _outlined(_square(corners: (0, 0, 0, 0))),
  .rounded: _outlined(_square(corners: (0.4, 0.4, 0.4, 0.4))),
  .circle: _outlined(_square(corners: (1, 1, 1, 1))),
  .leaf: _outlined(_square(corners: (0.7, 0, 0.7, 0))),
  .sketch: _outlined(_addSketch),
  .octagon: _outlined(_polygon((cx, cy, half) => octagonPoints(cx: cx, cy: cy, half: half, cut: 0.3 * half))),
  .pixel: _pixelFinder,
  .flower: _outlined(_polygon((cx, cy, half) => flowerPoints(cx: cx, cy: cy, radius: half))),
  .notched: _outlined(
    _polygon((cx, cy, half) => notchedPoints(cx: cx, cy: cy, half: half, notch: 0.17 * half)),
    // A notched ring has a square hole. Notches in the hole make the corners of the ring too thin.
    hole: _square(corners: (0, 0, 0, 0)),
  ),
  .beads: _beadsFinder,
  .telegraph: (ring: addTelegraphRing, center: addTelegraphKnob),
  .wreath: (ring: addWreath, center: addGiftCenter),
  .snow: snowFinder,
  .peppermint: peppermintFinder,
  .garland: garlandFinder,
  .cookie: cookieFinder,
  .easterEgg: easterEggFinder,
  .paw: pawFinder,
  .nest: nestFinder,
  .daisy: daisyFinder,
  .basket: basketFinder,
  .pumpkin: pumpkinFinder,
  .mist: mistFinder,
  .moon: moonFinder,
  .web: webFinder,
  .lollipop: lollipopFinder,
};

/// Adds a shape of side `2 * half` around ([cx], [cy]). If [hole] is `true`, the shape goes counterclockwise.
typedef _Outline = void Function(
  PathBuilder builder, {
  required double cx,
  required double cy,
  required double half,
  bool hole,
});

/// Returns the drawing of a finder pattern with the shape [outline]. The hole of the ring has the shape [hole].
FinderDrawers _outlined(_Outline outline, {_Outline? hole}) => (
  ring: (parts, {required cx, required cy}) {
    outline(parts.main, cx: cx, cy: cy, half: 3.5);
    (hole ?? outline)(parts.main, cx: cx, cy: cy, half: 2.5, hole: true);
  },
  center: (parts, {required cx, required cy}) => outline(parts.main, cx: cx, cy: cy, half: 1.5),
);

/// Returns a square. The radius of each corner is a part of half its side.
_Outline _square({required Corners corners}) => (builder, {required cx, required cy, required half, hole = false}) {
  final (a, b, c, d) = corners;
  builder.rect(
    x: cx - half,
    y: cy - half,
    width: 2 * half,
    height: 2 * half,
    corners: (a * half, b * half, c * half, d * half),
    hole: hole,
  );
};

_Outline _polygon(List<ShapePoint> Function(double cx, double cy, double half) pointsOf) =>
    (builder, {required cx, required cy, required half, hole = false}) =>
        addShape(builder, pointsOf(cx, cy, half), hole: hole);

/// A small square for each module of the ring, with gaps only between the modules along the ring. A line through the
/// center crosses no gap.
///
/// The center is one square. A gap between squares of the center crosses each scan line of a decoder.
final FinderDrawers _pixelFinder = finderOf(
  ring: (pens) => _forRing((x, y) => pens.main.rect(x - 0.44, y - 0.44, width: 0.88, height: 0.88, r: 0.08)),
  center: (pens) => pens.main.rect(-1.44, -1.44, width: 2.88, height: 2.88, r: 0.08),
);

/// A bead for each module. It goes a little out of its module, so that a line through the center crosses no gap.
final FinderDrawers _beadsFinder = finderOf(
  ring: (pens) => _forRing((x, y) => pens.main.circle(x, y, r: 0.56)),
  center: (pens) {
    for (var row = -1.0; row <= 1; row++) {
      for (var column = -1.0; column <= 1; column++) {
        pens.main.circle(column, row, r: 0.6);
      }
    }
  },
);

/// Calls [draw] with the center of each module of the ring.
void _forRing(void Function(double x, double y) draw) {
  for (var row = -3.0; row <= 3; row++) {
    for (var column = -3.0; column <= 3; column++) {
      if (row.abs() == 3 || column.abs() == 3) draw(column, row);
    }
  }
}

/// Adds a square of side `2 * half` around ([cx], [cy]) with edges that move up to 0.06 modules in or out.
void _addSketch(
  PathBuilder builder, {
  required double cx,
  required double cy,
  required double half,
  bool hole = false,
}) {
  final steps = (2 * half / 0.5).round();
  final points = <ShapePoint>[];
  for (final (side, (dx, dy)) in [(1.0, 0.0), (0.0, 1.0), (-1.0, 0.0), (0.0, -1.0)].indexed) {
    final (startX, startY) = (cx - half * (dx - dy), cy - half * (dy + dx));
    for (var i = 0; i < steps; i++) {
      final wobble = 0.12 * (moduleNoise((cx * 4).round() + i, (cy * 4).round() + side, (half * 4).round()) - 0.5);
      final along = 2 * half * i / steps;
      points.add((x: startX + dx * along - dy * wobble, y: startY + dy * along + dx * wobble));
    }
  }
  builder.polygon(hole ? points.reversed.toList() : points);
}
