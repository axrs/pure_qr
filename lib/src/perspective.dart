import 'package:pure_qr/src/alignment_grid.dart';
import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/image_point.dart';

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

/// The modules from `start` to the module before `end`.
typedef _Span = ({int start, int end});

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
  final code = _lightCode(size, out: out);
  final all = (start: 0, end: size);
  _readModules(
    perspectiveOf(from: from, to: to),
    bitmap,
    out: code,
    rows: all,
    columns: all,
  );
  return code;
}

/// Reads only the modules of the format information and of the version information of a code, and writes them to [out].
///
/// The other modules are light. Each module that the function reads has the same value as in [sampleCode]. Thus, if
/// `readCodeInfo` gives `null` for this result, it also gives `null` for the result of [sampleCode].
Bitmap sampleCodeInfo(
  Bitmap bitmap, {
  required int size,
  required List<ImagePoint> from,
  required List<ImagePoint> to,
  Bitmap? out,
}) {
  final code = _lightCode(size, out: out);
  final transform = perspectiveOf(from: from, to: to);
  // The information is near the three finder patterns: in the first 9 lines and in the last 11 lines.
  const near = (start: 0, end: 9);
  final far = (start: size - 11, end: size);
  for (final (rows, columns) in [(near, near), (near, far), (far, near)]) {
    _readModules(transform, bitmap, out: code, rows: rows, columns: columns);
  }
  return code;
}

/// Reads a code of [size] x [size] modules from [bitmap], and writes it to [out].
///
/// Each cell of the [grid] has its own transform. Thus the function can read a code on paper that is not flat.
Bitmap sampleGrid(Bitmap bitmap, AlignmentGrid grid, {required int size, Bitmap? out}) {
  final code = _lightCode(size, out: out);
  final (:lines, :nodes) = grid;
  final spans = _spansOf(lines, size: size);
  for (final (row, rows) in spans.indexed) {
    for (final (column, columns) in spans.indexed) {
      final transform = perspectiveOf(
        from: [nodes[row][column], nodes[row][column + 1], nodes[row + 1][column + 1], nodes[row + 1][column]],
        to: [
          (x: lines[column], y: lines[row]),
          (x: lines[column + 1], y: lines[row]),
          (x: lines[column + 1], y: lines[row + 1]),
          (x: lines[column], y: lines[row + 1]),
        ],
      );
      _readModules(transform, bitmap, out: code, rows: rows, columns: columns);
    }
  }
  return code;
}

/// Returns the modules between each pair of lines. The first and the last span go to the edges of the code.
List<_Span> _spansOf(List<double> lines, {required int size}) => [
  for (var i = 0; i + 1 < lines.length; i++)
    (start: i == 0 ? 0 : lines[i].toInt(), end: i + 2 == lines.length ? size : lines[i + 1].toInt()),
];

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

/// Returns a bitmap for a code with only light modules. It is [out], if [out] is not `null`.
Bitmap _lightCode(int size, {Bitmap? out}) {
  final code = out ?? Bitmap(width: size, height: size);
  return code
    ..reset(width: size, height: size)
    ..rectV(c: (x: 0, y: 0), size: (width: size, height: size), v: false);
}

/// Adds the dark modules of a part of the code to [out].
void _readModules(
  Perspective transform,
  Bitmap bitmap, {
  required Bitmap out,
  required _Span rows,
  required _Span columns,
}) {
  final Perspective(:a, :b, :c, :d, :e, :f, :g, :h, :i) = transform;
  final Bitmap(:width, :height, wordsPerRow: perRow, valueWords: pixels) = bitmap;
  final modules = out.valueWords;
  for (var row = rows.start; row < rows.end; row++) {
    final v = row + 0.5;
    final (bv, ev, hv) = (b * v, e * v, h * v);
    final base = row * out.wordsPerRow;
    for (var column = columns.start; column < columns.end; column++) {
      final u = column + 0.5;
      final divisor = g * u + hv + i;
      final x = _limit((a * u + bv + c) / divisor, width);
      final y = _limit((d * u + ev + f) / divisor, height);
      final isDark = (pixels[y * perRow + (x >> 5)] >> (x & 31)) & 1;
      modules[base + (column >> 5)] |= isDark << (column & 31);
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
