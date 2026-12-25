import 'package:pure_codes/src/core/image_point.dart';

/// A perspective transform as 3 rows of 3 values. It moves a position in a code to its position in the image.
typedef Perspective = List<List<double>>;

/// Returns the transform that moves the four points [to] in the code to the four points [from] in the image.
Perspective perspectiveOf({required List<ImagePoint> from, required List<ImagePoint> to}) =>
    _multiply(_fromUnitSquare(from), _invert(_fromUnitSquare(to)));

/// Returns the position in the image of a position in the code.
ImagePoint project(Perspective transform, ImagePoint module) {
  final [[a, b, c], [d, e, f], [g, h, i]] = transform;
  final divisor = g * module.x + h * module.y + i;
  return (x: (a * module.x + b * module.y + c) / divisor, y: (d * module.x + e * module.y + f) / divisor);
}

/// Returns the transform that moves the corners of a square with the side 1 to [corners].
Perspective _fromUnitSquare(List<ImagePoint> corners) {
  final [p0, p1, p2, p3] = corners;
  final dx3 = p0.x - p1.x + p2.x - p3.x;
  final dy3 = p0.y - p1.y + p2.y - p3.y;
  if (dx3 == 0.0 && dy3 == 0.0) {
    return [
      [p1.x - p0.x, p2.x - p1.x, p0.x],
      [p1.y - p0.y, p2.y - p1.y, p0.y],
      [0, 0, 1],
    ];
  }
  final (dx1, dy1) = (p1.x - p2.x, p1.y - p2.y);
  final (dx2, dy2) = (p3.x - p2.x, p3.y - p2.y);
  final divisor = dx1 * dy2 - dx2 * dy1;
  final g = (dx3 * dy2 - dx2 * dy3) / divisor;
  final h = (dx1 * dy3 - dx3 * dy1) / divisor;
  return [
    [p1.x - p0.x + g * p1.x, p3.x - p0.x + h * p3.x, p0.x],
    [p1.y - p0.y + g * p1.y, p3.y - p0.y + h * p3.y, p0.y],
    [g, h, 1],
  ];
}

/// Returns the inverse of [matrix], but with another scale. The scale of a perspective transform has no effect.
Perspective _invert(Perspective matrix) {
  final [[a, b, c], [d, e, f], [g, h, i]] = matrix;
  return [
    [e * i - h * f, h * c - b * i, b * f - e * c],
    [g * f - d * i, a * i - g * c, d * c - a * f],
    [d * h - g * e, g * b - a * h, a * e - d * b],
  ];
}

Perspective _multiply(Perspective left, Perspective right) => [
  for (final row in left)
    [for (var i = 0; i < 3; i++) row[0] * right[0][i] + row[1] * right[1][i] + row[2] * right[2][i]],
];
