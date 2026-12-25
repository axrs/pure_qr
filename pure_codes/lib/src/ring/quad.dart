import 'dart:math' as math;

import 'package:pure_codes/src/core/image_point.dart';
import 'package:pure_codes/src/ring/region.dart';

/// The four corners of a shape in the image, clockwise.
typedef Quad = List<ImagePoint>;

/// The smallest part of the quad that the outline of the region must fill. One corner of a code can be missing.
const _minFill = 0.72;

/// The largest ratio of two sides of a quad.
const _maxSideRatio = 5;

/// Returns the smallest convex outline around [region], clockwise.
List<ImagePoint> outlineOf(Region region) => [
  ..._bend(_pointsOf(region, region.rights)),
  ..._bend(_pointsOf(region, region.lefts).toList().reversed),
];

Iterable<ImagePoint> _pointsOf(Region region, List<int> positions) => [
  for (final (row, x) in positions.indexed) ...[
    (x: x.toDouble(), y: (region.top + row).toDouble()),
    (x: x.toDouble(), y: (region.top + row + 1).toDouble()),
  ],
];

/// Returns the points at which a line around [points] bends. All the bends are to the right.
List<ImagePoint> _bend(Iterable<ImagePoint> points) {
  final line = <ImagePoint>[];
  for (final point in points) {
    while (line.length > 1 && _cross(line[line.length - 2], line.last, point) <= 0) {
      line.removeLast();
    }
    line.add(point);
  }
  return line;
}

/// Returns two times the area of the triangle. It is positive if the points are clockwise in the image.
double _cross(ImagePoint a, ImagePoint b, ImagePoint c) => (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x);

/// Returns the quad that has the long sides of [outline], or `null` if the outline is not almost a quad.
///
/// The function removes the side that changes the area by the smallest value, until there are 4 sides. The sides next to
/// it become longer. Thus a corner that is missing in the image comes back.
Quad? quadOf(List<ImagePoint> outline) {
  final corners = [...outline];
  while (corners.length > 4) {
    final side = _cheapestSide(corners);
    if (side == null) return null;
    corners[side.index] = side.corner;
    corners.removeAt((side.index + 1) % corners.length);
  }
  return corners.length == 4 && _isPlausible(corners, area: _areaOf(outline)) ? corners : null;
}

({int index, ImagePoint corner})? _cheapestSide(List<ImagePoint> corners) {
  var best = double.infinity;
  ({int index, ImagePoint corner})? result;
  for (var i = 0; i < corners.length; i++) {
    ImagePoint at(int offset) => corners[(i + offset + corners.length) % corners.length];
    final corner = crossingOf((at(-1), at(0)), (at(1), at(2)));
    if (corner == null) continue;
    final area = -_cross(at(0), at(1), corner);
    // The new corner must be on the outer side. If not, the two sides move away from each other.
    if (area < 0 || area >= best) continue;
    best = area;
    result = (index: i, corner: corner);
  }
  return result;
}

/// Returns the point where two lines cross, or `null` if they are parallel. Each line goes through two points.
ImagePoint? crossingOf((ImagePoint, ImagePoint) first, (ImagePoint, ImagePoint) second) {
  final (a, b) = first;
  final (c, d) = second;
  final (dx1, dy1) = (b.x - a.x, b.y - a.y);
  final (dx2, dy2) = (d.x - c.x, d.y - c.y);
  final divisor = dx1 * dy2 - dy1 * dx2;
  if (divisor.abs() < 1e-9) return null;
  final part = ((c.x - a.x) * dy2 - (c.y - a.y) * dx2) / divisor;
  return (x: a.x + part * dx1, y: a.y + part * dy1);
}

double _areaOf(List<ImagePoint> corners) {
  var area = 0.0;
  for (var i = 1; i + 1 < corners.length; i++) {
    area += _cross(corners.first, corners[i], corners[i + 1]);
  }
  return area / 2;
}

bool _isPlausible(Quad quad, {required double area}) {
  final sides = [for (var i = 0; i < 4; i++) distanceBetween(quad[i], quad[(i + 1) % 4])];
  return sides.reduce(math.max) <= _maxSideRatio * sides.reduce(math.min) && area >= _minFill * _areaOf(quad);
}

/// Returns `true` if [point] is in the convex [shape].
bool isInQuad(List<ImagePoint> shape, ImagePoint point) =>
    [for (var i = 0; i < shape.length; i++) _cross(shape[i], shape[(i + 1) % shape.length], point)]
        .every((side) => side >= 0);

/// Returns the middle of the corners of [shape].
ImagePoint middleOf(List<ImagePoint> shape) => (
  x: shape.fold(0.0, (sum, corner) => sum + corner.x) / shape.length,
  y: shape.fold(0.0, (sum, corner) => sum + corner.y) / shape.length,
);
