import 'dart:math' as math;

import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/image_point.dart';
import 'package:pure_qr/src/pattern.dart';

/// The distance from the center of a finder pattern to the middle of its dark ring, in modules.
const _ringCenter = 3.0;

/// The scan stops if the edge is not in this distance from the middle of the ring, in modules.
const _maxSearch = 1.5;

/// The lines of the scan, as distances from the center of the finder pattern, in modules.
const _offsets = [-2.5, -2.0, -1.5, -1.0, -0.5, 0.0, 0.5, 1.0, 1.5, 2.0, 2.5];

/// The smallest number of edge points for a line.
const _minPoints = 5;

/// A line through `point` with the direction (`dx`, `dy`).
typedef _Line = ({ImagePoint point, double dx, double dy});

/// Returns the bottom right corner of the code with the finder patterns [trio], or `null` if its edges are not clear.
///
/// The right edge of the top right pattern and the bottom edge of the bottom left pattern are on the edges of the code.
/// The corner is where these two lines cross. This is also correct for a code that the camera sees from the side.
ImagePoint? estimateCorner(Bitmap bitmap, FinderPoints trio, {required int size}) {
  final (topLeft, topRight, bottomLeft) = trio;
  final right = _stepFrom(topLeft, topRight, size: size);
  final down = _stepFrom(topLeft, bottomLeft, size: size);
  final rightEdge = _findEdge(bitmap, topRight, along: right, across: down);
  final bottomEdge = _findEdge(bitmap, bottomLeft, along: down, across: right);
  return rightEdge == null || bottomEdge == null ? null : _cross(rightEdge, bottomEdge);
}

/// Returns the step of one module in the direction from [from] to [to].
ImagePoint _stepFrom(Pattern from, Pattern to, {required int size}) =>
    (x: (to.x - from.x) / (size - 7), y: (to.y - from.y) / (size - 7));

/// Returns the edge of [finder] in the direction [along].
_Line? _findEdge(Bitmap bitmap, Pattern finder, {required ImagePoint along, required ImagePoint across}) {
  final points = [
    for (final offset in _offsets)
      ?_findEdgePoint(bitmap, (x: finder.x + across.x * offset, y: finder.y + across.y * offset), along),
  ];
  return points.length < _minPoints ? null : _fitLine(points);
}

/// Returns the first light position after the dark ring.
ImagePoint? _findEdgePoint(Bitmap bitmap, ImagePoint start, ImagePoint along) {
  final step = math.min(0.25, 0.5 / math.sqrt(along.x * along.x + along.y * along.y));
  for (var distance = _ringCenter; distance < _ringCenter + _maxSearch; distance += step) {
    final x = start.x + along.x * distance;
    final y = start.y + along.y * distance;
    if (x < 0 || y < 0 || x >= bitmap.width || y >= bitmap.height) return null;
    if (bitmap.get(x: x.toInt(), y: y.toInt())) continue;
    return distance == _ringCenter ? null : (x: x - along.x * step / 2, y: y - along.y * step / 2);
  }
  return null;
}

/// Returns the line with the smallest sum of squared distances to [points].
_Line _fitLine(List<ImagePoint> points) {
  final x = points.fold(0.0, (sum, point) => sum + point.x) / points.length;
  final y = points.fold(0.0, (sum, point) => sum + point.y) / points.length;
  var (xx, xy, yy) = (0.0, 0.0, 0.0);
  for (final point in points) {
    xx += (point.x - x) * (point.x - x);
    xy += (point.x - x) * (point.y - y);
    yy += (point.y - y) * (point.y - y);
  }
  final angle = math.atan2(2 * xy, xx - yy) / 2;
  return (point: (x: x, y: y), dx: math.cos(angle), dy: math.sin(angle));
}

ImagePoint? _cross(_Line a, _Line b) {
  final divisor = a.dx * b.dy - a.dy * b.dx;
  if (divisor.abs() < 0.1) return null;
  final distance = ((b.point.x - a.point.x) * b.dy - (b.point.y - a.point.y) * b.dx) / divisor;
  return (x: a.point.x + a.dx * distance, y: a.point.y + a.dy * distance);
}
