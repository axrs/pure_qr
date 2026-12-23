import 'dart:math' as math;

import 'package:pure_qr/src/drawing.dart';

/// A point of a shape, in modules.
typedef ShapePoint = ({double x, double y});

/// Adds [points] as one closed shape. If [hole] is `true`, the shape goes counterclockwise.
///
/// The points go clockwise, as the other shapes of [PathBuilder].
void addShape(PathBuilder builder, List<ShapePoint> points, {bool hole = false}) =>
    builder.polygon(hole ? points.reversed.toList() : points);

/// Returns the corners of a square of side `2 * half` around ([cx], [cy]), with the corners cut by [cut].
List<ShapePoint> octagonPoints({required double cx, required double cy, required double half, required double cut}) {
  final (l, t, r, b) = (cx - half, cy - half, cx + half, cy + half);
  return [
    (x: l + cut, y: t),
    (x: r - cut, y: t),
    (x: r, y: t + cut),
    (x: r, y: b - cut),
    (x: r - cut, y: b),
    (x: l + cut, y: b),
    (x: l, y: b - cut),
    (x: l, y: t + cut),
  ];
}

/// Returns the corners of a square of side `2 * half` around ([cx], [cy]), with a square [notch] out of each corner.
List<ShapePoint> notchedPoints({required double cx, required double cy, required double half, required double notch}) {
  final (l, t, r, b) = (cx - half, cy - half, cx + half, cy + half);
  return [
    (x: l + notch, y: t),
    (x: r - notch, y: t),
    (x: r - notch, y: t + notch),
    (x: r, y: t + notch),
    (x: r, y: b - notch),
    (x: r - notch, y: b - notch),
    (x: r - notch, y: b),
    (x: l + notch, y: b),
    (x: l + notch, y: b - notch),
    (x: l, y: b - notch),
    (x: l, y: t + notch),
    (x: l + notch, y: t + notch),
  ];
}

/// Returns the edge of a flower around ([cx], [cy]) with 8 petals. The petals point along the axes and the diagonals.
///
/// The radius changes from 0.94 to 1.06 times [radius], so that the flower is as wide as a circle of [radius].
List<ShapePoint> flowerPoints({required double cx, required double cy, required double radius}) => [
  for (var i = 0; i < 96; i++)
    (
      x: cx + radius * (1 + 0.06 * math.cos(8 * i * math.pi / 48)) * math.cos(i * math.pi / 48),
      y: cy + radius * (1 + 0.06 * math.cos(8 * i * math.pi / 48)) * math.sin(i * math.pi / 48),
    ),
];

/// Returns the corners of a star around ([cx], [cy]) with a number of [points]. The first point is at the top.
List<ShapePoint> starPoints({
  required double cx,
  required double cy,
  required double outer,
  required double inner,
  int points = 5,
}) => [
  for (var i = 0; i < 2 * points; i++)
    (
      x: cx + (i.isEven ? outer : inner) * math.sin(i * math.pi / points),
      y: cy - (i.isEven ? outer : inner) * math.cos(i * math.pi / points),
    ),
];

/// Returns the corners of a rectangle of [width] and [height] around ([cx], [cy]), turned by [angle] radians.
List<ShapePoint> turnedRectPoints({
  required double cx,
  required double cy,
  required double width,
  required double height,
  required double angle,
}) {
  final (cos, sin) = (math.cos(angle), math.sin(angle));
  return [
    for (final (dx, dy) in [(-1, -1), (1, -1), (1, 1), (-1, 1)])
      (
        x: cx + dx * width / 2 * cos - dy * height / 2 * sin,
        y: cy + dx * width / 2 * sin + dy * height / 2 * cos,
      ),
  ];
}

/// Adds a heart that fills a square of side [size] around ([cx], [cy]): a square that stands on a corner, and two
/// circles on its two top edges.
void addHeart(PathBuilder builder, {required double cx, required double cy, required double size}) {
  final d = 0.42 * size;
  final middle = cy + 0.08 * size;
  addShape(builder, [(x: cx, y: middle - d), (x: cx + d, y: middle), (x: cx, y: middle + d), (x: cx - d, y: middle)]);
  final r = d * math.sqrt1_2;
  builder
    ..circle(cx: cx - d / 2, cy: middle - d / 2, r: r)
    ..circle(cx: cx + d / 2, cy: middle - d / 2, r: r);
}

/// Adds a plus sign that fills a square of side [size] around ([cx], [cy]). Each arm is 0.46 of [size] wide.
void addPlus(PathBuilder builder, {required double cx, required double cy, required double size}) {
  final (half, arm) = (size / 2, 0.23 * size);
  builder
    ..rect(x: cx - half, y: cy - arm, width: size, height: 2 * arm)
    ..rect(x: cx - arm, y: cy - half, width: 2 * arm, height: size);
}

/// Adds 3 x 3 small squares in a square of side [size] around ([cx], [cy]), with a narrow gap between them.
void addPixelGrid(PathBuilder builder, {required double cx, required double cy, required double size}) {
  final (pitch, side) = (size / 3, 0.82 * size / 3);
  for (var row = -1; row <= 1; row++) {
    for (var column = -1; column <= 1; column++) {
      final (x, y) = (cx + column * pitch, cy + row * pitch);
      builder.rect(x: x - side / 2, y: y - side / 2, width: side, height: side);
    }
  }
}
