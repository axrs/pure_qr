import 'package:pure_qr/src/drawing.dart';
import 'package:pure_qr/src/module_cells.dart';
import 'package:pure_qr/src/shape_paths.dart';
import 'package:pure_qr/src/shapes.dart';
import 'package:pure_qr/src/themed_shapes.dart';

/// Adds the ring or the center of one finder pattern around ([cx], [cy]) to [parts].
typedef FinderDrawer = void Function(ShapeParts parts, {required double cx, required double cy});

/// The drawing of the ring and of the center for each shape.
final finderDrawers = <QrFinderShape, ({FinderDrawer ring, FinderDrawer center})>{
  .square: _oneColor(.square),
  .rounded: _oneColor(.rounded),
  .circle: _oneColor(.circle),
  .leaf: _oneColor(.leaf),
  .sketch: _oneColor(.sketch),
  .octagon: _oneColor(.octagon),
  .pixel: _oneColor(.pixel),
  .flower: _oneColor(.flower),
  .notched: _oneColor(.notched),
  .beads: _oneColor(.beads),
  .telegraph: (ring: addTelegraphRing, center: addTelegraphKnob),
  .wreath: (ring: addWreath, center: addGiftCenter),
};

/// Returns the drawing of a shape that uses only the main part.
({FinderDrawer ring, FinderDrawer center}) _oneColor(QrFinderShape shape) => (
  ring: (parts, {required cx, required cy}) => _addFinderPart(parts.main, shape, cx: cx, cy: cy, ring: true),
  center: (parts, {required cx, required cy}) => _addFinderPart(parts.main, shape, cx: cx, cy: cy, ring: false),
);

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

/// Adds the ring of 7 modules, or the center of 3 modules, of a finder pattern around ([cx], [cy]).
void _addFinderPart(
  PathBuilder builder,
  QrFinderShape shape, {
  required double cx,
  required double cy,
  required bool ring,
}) {
  // The center of a pixel finder is one block. A gap between blocks of the center crosses each scan line of a decoder.
  if (shape == .pixel && !ring) {
    return builder.rect(x: cx - 1.44, y: cy - 1.44, width: 2.88, height: 2.88, corners: (0.08, 0.08, 0.08, 0.08));
  }
  if (shape == .pixel || shape == .beads) return _addFinderPieces(builder, shape, cx: cx, cy: cy, ring: ring);
  if (!ring) return _addFinderShape(builder, shape, cx: cx, cy: cy, half: 1.5);
  _addFinderShape(builder, shape, cx: cx, cy: cy, half: 3.5);
  // A notched ring has a square hole. Notches in the hole make the corners of the ring too thin.
  _addFinderShape(builder, shape == .notched ? .square : shape, cx: cx, cy: cy, half: 2.5, hole: true);
}

/// Adds a small shape for each module of the ring, or of the center, of a finder pattern around ([cx], [cy]).
///
/// A bead goes a little out of its module, so that a line through the center of the pattern crosses no gap. A pixel
/// block of the ring has gaps only between the modules along the ring. A line through the center crosses no gap.
void _addFinderPieces(
  PathBuilder builder,
  QrFinderShape shape, {
  required double cx,
  required double cy,
  required bool ring,
}) {
  final last = ring ? 3 : 1;
  for (var row = -last; row <= last; row++) {
    for (var column = -last; column <= last; column++) {
      if (ring && row.abs() != last && column.abs() != last) continue;
      final (x, y) = (cx + column, cy + row);
      if (shape == .beads) {
        builder.circle(cx: x, cy: y, r: ring ? 0.56 : 0.6);
      } else {
        builder.rect(x: x - 0.44, y: y - 0.44, width: 0.88, height: 0.88, corners: (0.08, 0.08, 0.08, 0.08));
      }
    }
  }
}

/// Adds a finder shape of side `2 * half` around ([cx], [cy]). If [hole] is `true`, the shape goes counterclockwise.
void _addFinderShape(
  PathBuilder builder,
  QrFinderShape shape, {
  required double cx,
  required double cy,
  required double half,
  bool hole = false,
}) {
  void polygon(List<ShapePoint> points) => addShape(builder, points, hole: hole);
  void square({Corners corners = (0, 0, 0, 0)}) =>
      builder.rect(x: cx - half, y: cy - half, width: 2 * half, height: 2 * half, corners: corners, hole: hole);
  final r = 0.4 * half;
  return switch (shape) {
    .octagon => polygon(octagonPoints(cx: cx, cy: cy, half: half, cut: 0.3 * half)),
    .notched => polygon(notchedPoints(cx: cx, cy: cy, half: half, notch: 0.17 * half)),
    .flower => polygon(flowerPoints(cx: cx, cy: cy, radius: half)),
    .sketch => _addSketch(builder, cx: cx, cy: cy, half: half, hole: hole),
    .rounded => square(corners: (r, r, r, r)),
    .circle => square(corners: (half, half, half, half)),
    .leaf => square(corners: (0.7 * half, 0, 0.7 * half, 0)),
    .square || .pixel || .beads || .telegraph || .wreath => square(),
  };
}
