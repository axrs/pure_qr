import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/image_point.dart';
import 'package:pure_qr/src/pattern.dart';

/// The size of a finder pattern, in modules.
const _finderModules = 7.0;

/// Returns the size of a module in pixels, from the finder patterns [first] and [second].
///
/// The line between the two centers crosses each pattern. The result is not a number if no pattern has a clear edge.
double measureModuleSize(Bitmap bitmap, Pattern first, Pattern second) {
  final size1 = measureFinder(bitmap, centerOf(first), centerOf(second));
  final size2 = measureFinder(bitmap, centerOf(second), centerOf(first));
  if (size1.isNaN) return size2 / _finderModules;
  if (size2.isNaN) return size1 / _finderModules;
  return (size1 + size2) / (2 * _finderModules);
}

/// Returns the length of the finder pattern with the center [from], on the line to [to] and on the opposite line.
double measureFinder(Bitmap bitmap, ImagePoint from, ImagePoint to) =>
    _measureToEdge(bitmap, from, to) + _measureToEdge(bitmap, from, _oppositeOf(bitmap, from, to)) - 1.0;

/// Returns the point on the other side of [from]. If it is not in the bitmap, the line stops at the edge.
ImagePoint _oppositeOf(Bitmap bitmap, ImagePoint from, ImagePoint to) {
  final horizontal = _limitToEdge(from.x, from.x - (to.x - from.x), size: bitmap.width);
  final vertical = _limitToEdge(from.y, from.y - (to.y - from.y) * horizontal.scale, size: bitmap.height);
  return (x: from.x + (horizontal.end - from.x) * vertical.scale, y: vertical.end);
}

/// Returns the nearest position to [end] that is in the bitmap, and the part of the line that remains.
({double end, double scale}) _limitToEdge(double start, double end, {required int size}) {
  if (end < 0) return (end: 0, scale: start / (start - end));
  if (end >= size) return (end: size - 1.0, scale: (size - 1 - start) / (end - start));
  return (end: end, scale: 1);
}

/// Returns the distance from the dark center [from] to the end of the next dark run, on the line to [to].
///
/// This is the algorithm of Bresenham. A steep line first gets its `x` and `y` exchanged, so that each step goes one
/// pixel along `x`.
double _measureToEdge(Bitmap bitmap, ImagePoint from, ImagePoint to) {
  final isSteep = (to.y - from.y).abs() > (to.x - from.x).abs();
  final start = isSteep ? _exchange(from) : from;
  final end = isSteep ? _exchange(to) : to;
  final (dx, dy) = ((end.x - start.x).abs(), (end.y - start.y).abs());
  final (stepX, stepY) = (start.x >= end.x ? -1 : 1, start.y >= end.y ? -1 : 1);
  var error = -dx / 2.0;
  var edges = 0;
  var y = start.y;
  for (var x = start.x; x != end.x + stepX; x += stepX) {
    final isDark = _readPixel(bitmap, isSteep ? (x: y, y: x) : (x: x, y: y));
    if (isDark == null) break;
    if ((edges == 1) == isDark && ++edges == 3) return distanceBetween((x: x, y: y), start);
    error += dy;
    if (error <= 0) continue;
    if (y == end.y) break;
    y += stepY;
    error -= dx;
  }
  return edges == 2 ? distanceBetween((x: end.x + stepX, y: end.y), start) : .nan;
}

ImagePoint _exchange(ImagePoint point) => (x: point.y, y: point.x);

/// Returns `true` for a dark pixel, and `null` outside the bitmap. The steps can go past a target that is not on a whole
/// pixel.
bool? _readPixel(Bitmap bitmap, ImagePoint point) {
  final x = point.x.toInt();
  final y = point.y.toInt();
  return bitmap.isInside(x: x, y: y) ? bitmap.get(x: x, y: y) : null;
}
