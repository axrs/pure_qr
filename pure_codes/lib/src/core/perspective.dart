import 'package:pure_codes/src/core/image_point.dart';

/// A row of a [Perspective].
typedef PerspectiveRow = (double, double, double);

/// A perspective transform as 3 rows of 3 values. It moves a position in a code to its position in the image.
///
/// The values are fields, because a decoder uses a transform for each module.
final class Perspective {
  /// Creates a transform from its rows.
  Perspective(PerspectiveRow first, PerspectiveRow second, PerspectiveRow third)
    : a = first.$1,
      b = first.$2,
      c = first.$3,
      d = second.$1,
      e = second.$2,
      f = second.$3,
      g = third.$1,
      h = third.$2,
      i = third.$3;

  /// Returns the transform that moves the corners of a square with the side 1 to [corners].
  factory Perspective._fromUnitSquare(List<ImagePoint> corners) {
    final [p0, p1, p2, p3] = corners;
    final dx3 = p0.x - p1.x + p2.x - p3.x;
    final dy3 = p0.y - p1.y + p2.y - p3.y;
    if (dx3 == 0.0 && dy3 == 0.0) {
      return .new((p1.x - p0.x, p2.x - p1.x, p0.x), (p1.y - p0.y, p2.y - p1.y, p0.y), (0, 0, 1));
    }
    final (dx1, dy1) = (p1.x - p2.x, p1.y - p2.y);
    final (dx2, dy2) = (p3.x - p2.x, p3.y - p2.y);
    final divisor = dx1 * dy2 - dx2 * dy1;
    final g = (dx3 * dy2 - dx2 * dy3) / divisor;
    final h = (dx1 * dy3 - dx3 * dy1) / divisor;
    return .new(
      (p1.x - p0.x + g * p1.x, p3.x - p0.x + h * p3.x, p0.x),
      (p1.y - p0.y + g * p1.y, p3.y - p0.y + h * p3.y, p0.y),
      (g, h, 1),
    );
  }

  /// The first row.
  final double a;

  /// See [a].
  final double b;

  /// See [a].
  final double c;

  /// The second row.
  final double d;

  /// See [d].
  final double e;

  /// See [d].
  final double f;

  /// The third row.
  final double g;

  /// See [g].
  final double h;

  /// See [g].
  final double i;

  /// The inverse, but with another scale. The scale of a perspective transform has no effect.
  Perspective get _inverse => .new(
    (e * i - h * f, h * c - b * i, b * f - e * c),
    (g * f - d * i, a * i - g * c, d * c - a * f),
    (d * h - g * e, g * b - a * h, a * e - d * b),
  );

  Perspective _times(Perspective o) => .new(
    (a * o.a + b * o.d + c * o.g, a * o.b + b * o.e + c * o.h, a * o.c + b * o.f + c * o.i),
    (d * o.a + e * o.d + f * o.g, d * o.b + e * o.e + f * o.h, d * o.c + e * o.f + f * o.i),
    (g * o.a + h * o.d + i * o.g, g * o.b + h * o.e + i * o.h, g * o.c + h * o.f + i * o.i),
  );
}

/// Returns the transform that moves the four points [to] in the code to the four points [from] in the image.
Perspective perspectiveOf({required List<ImagePoint> from, required List<ImagePoint> to}) =>
    Perspective._fromUnitSquare(from)._times(Perspective._fromUnitSquare(to)._inverse);

/// Returns the position in the image of a position in the code.
ImagePoint project(Perspective transform, ImagePoint module) {
  final (:x, :y) = module;
  final divisor = transform.g * x + transform.h * y + transform.i;
  return (
    x: (transform.a * x + transform.b * y + transform.c) / divisor,
    y: (transform.d * x + transform.e * y + transform.f) / divisor,
  );
}
