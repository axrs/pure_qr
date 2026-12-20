import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/image_point.dart';

/// A perspective transform as 3 rows of 3 values.
typedef _Matrix = List<List<double>>;

/// Reads a code of [size] x [size] modules from [bitmap], and writes it to [out].
///
/// The four points [from] in the image are the same as the four points [to] in the code.
Bitmap sampleCode(
  Bitmap bitmap, {
  required int size,
  required List<ImagePoint> from,
  required List<ImagePoint> to,
  Bitmap? out,
}) {
  final transform = _multiply(_fromUnitSquare(from), _invert(_fromUnitSquare(to)));
  final code = (out ?? Bitmap(width: size, height: size))..reset(width: size, height: size);
  _readModules(transform, bitmap, out: code);
  return code;
}

void _readModules(_Matrix transform, Bitmap bitmap, {required Bitmap out}) {
  final [[a, b, c], [d, e, f], [g, h, i]] = transform;
  for (var row = 0; row < out.height; row++) {
    final v = row + 0.5;
    for (var column = 0; column < out.width; column++) {
      final u = column + 0.5;
      final divisor = g * u + h * v + i;
      final x = _limit((a * u + b * v + c) / divisor, bitmap.width);
      final y = _limit((d * u + e * v + f) / divisor, bitmap.height);
      out.set(
        x: column,
        y: row,
        v: bitmap.get(x: x, y: y),
      );
    }
  }
}

/// Returns the pixel at [position], or the nearest pixel of the bitmap.
@pragma('vm:prefer-inline')
int _limit(double position, int size) {
  // A position can be infinite or not a number, if the four points are almost on one line.
  if (!(position >= 0)) return 0;
  return position < size ? position.toInt() : size - 1;
}

/// Returns the transform that moves the corners of a square with the side 1 to [corners].
_Matrix _fromUnitSquare(List<ImagePoint> corners) {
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
_Matrix _invert(_Matrix matrix) {
  final [[a, b, c], [d, e, f], [g, h, i]] = matrix;
  return [
    [e * i - h * f, h * c - b * i, b * f - e * c],
    [g * f - d * i, a * i - g * c, d * c - a * f],
    [d * h - g * e, g * b - a * h, a * e - d * b],
  ];
}

_Matrix _multiply(_Matrix left, _Matrix right) => [
  for (final row in left)
    [for (var i = 0; i < 3; i++) row[0] * right[0][i] + row[1] * right[1][i] + row[2] * right[2][i]],
];
