import 'dart:math' as math;

import 'package:pure_qr/src/pattern.dart';

/// A position in an image or in a code, with parts of a pixel or of a module.
typedef ImagePoint = ({double x, double y});

/// Returns the center of [pattern].
ImagePoint centerOf(Pattern pattern) => (x: pattern.x, y: pattern.y);

/// Returns the distance between [a] and [b].
double distanceBetween(ImagePoint a, ImagePoint b) => math.sqrt(squaredDistanceBetween(a, b));

/// Returns the square of the distance between [a] and [b]. It is faster than [distanceBetween].
double squaredDistanceBetween(ImagePoint a, ImagePoint b) {
  final dx = a.x - b.x;
  final dy = a.y - b.y;
  return dx * dx + dy * dy;
}
