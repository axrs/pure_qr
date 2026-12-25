import 'dart:math' as math;

/// A position in an image or in a code, with parts of a pixel or of a module.
typedef ImagePoint = ({double x, double y});

/// Returns the distance between [a] and [b].
double distanceBetween(ImagePoint a, ImagePoint b) {
  final (dx, dy) = (a.x - b.x, a.y - b.y);
  return math.sqrt(dx * dx + dy * dy);
}
