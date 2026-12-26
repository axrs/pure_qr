import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_codes/src/barcode/line_elements.dart';
import 'package:pure_codes/src/barcode/scan_line.dart';
import 'package:pure_codes/src/core/gray_view.dart';
import 'package:pure_codes/src/core/image_point.dart';
import 'package:pure_codes/src/core/median.dart';
import 'package:pure_codes/src/maxicode/maxi_code_geometry.dart';

/// The number of elements on a line through the center: 6 bars, 4 spaces, and the light area in the center.
const _elements = 11;

/// The largest difference between two rings on a line, in comparison with the average width of a ring.
const _maxDifference = 0.45;

/// The number of directions in which the finder looks for the edges of the rings.
const _directions = 48;

/// The distance between two directions that the finder examines one after the other.
const _directionStep = 7;

/// The smallest part of the directions in which all the edges must be visible.
const _minVisible = 0.6;

/// The largest distance between an edge and its correct position, in modules. A ring has a width of 0.76.
const _maxShift = 0.35;

/// The largest ratio between the size of the rings and their size on one line. It is 1.8 for a tilt of 72°.
const _maxRatio = 1.9;

/// The smallest difference between the rings and the light areas between them.
const _minContrast = 12;

/// The three rings of a MaxiCode in the image. They are ellipses if the camera does not look straight at the code.
///
/// The image has the point (1, 0) of the flat code at ([xx], [xy]) from the center, and the point (0, 1) at ([yx], [yy]).
/// The turn of the code is not known.
final class RingShape {
  /// Creates a shape.
  const RingShape(this.center, {required this.xx, required this.xy, required this.yx, required this.yy});

  /// The center of the rings.
  final ImagePoint center;

  /// The parts of the transform, in pixels for each module.
  final double xx;

  /// See [xx].
  final double xy;

  /// See [xx].
  final double yx;

  /// See [xx].
  final double yy;

  /// The approximate distance between two modules, in pixels.
  double get module => math.sqrt((xx * yy - xy * yx).abs());

  /// Returns the point of the image for the point ([x], [y]) of a code with a [turn] in radians.
  ImagePoint pointAt(double x, double y, {required double turn}) {
    final (cos, sin) = (math.cos(turn), math.sin(turn));
    final (a, b) = (cos * x - sin * y, sin * x + cos * y);
    return (x: center.x + a * xx + b * yx, y: center.y + a * xy + b * yy);
  }
}

/// A point that can be the center of three rings, with the approximate size of a module.
typedef RingCenter = ({ImagePoint point, double module});

/// Returns the points on [line] that can be the center of three rings.
Iterable<RingCenter> findRingCenters(ScanLine line, LineElements elements) sync* {
  for (var first = 1; first + _elements < elements.length; first += 2) {
    if (!_isRings(elements, first)) continue;
    final (from, to) = (elements.edges[first + 5], elements.edges[first + 6]);
    yield (point: line.pointAt((from + to) / 2), module: elements.spanOf(first, _elements) / (2 * kMaxiRings.last));
  }
}

bool _isRings(LineElements elements, int first) {
  final total = elements.spanOf(first, _elements);
  final ring = total / (2 * kMaxiRings.last) * (kMaxiRings[1] - kMaxiRings[0]);
  final center = elements.widthOf(first + 5) / ring;
  if (center < 0.9 || center > 2.3) return false;
  // The ink makes the bars wider and the spaces thinner, so compare each kind with its own average.
  for (final positions in const [
    [0, 2, 4, 6, 8, 10],
    [1, 3, 7, 9],
  ]) {
    final widths = [for (final i in positions) elements.widthOf(first + i)];
    final average = widths.reduce((a, b) => a + b) / widths.length;
    if ((average / ring - 1).abs() > _maxDifference) return false;
    if (widths.any((width) => (width - average).abs() > _maxDifference * ring)) return false;
  }
  return true;
}

/// Measures the rings around [point]. Returns `null` if there are no three rings.
RingShape? measureRings(GrayView gray, ImagePoint point, {required double module}) {
  var center = point;
  RingShape? shape;
  // The second time, the center is more correct.
  for (var round = 0; round < 2; round++) {
    final edges = _edgesAround(gray, center, module: module);
    if (edges == null) return null;
    center = _middleOf(edges);
    shape = _shapeOf(center, [...edges.nonNulls]);
    if (shape == null) return null;
  }
  // The line that found the rings gives their size in one direction, and a tilt changes the other directions.
  final ratio = (shape?.module ?? 0) / module;
  return ratio > 1 / _maxRatio && ratio < _maxRatio ? shape : null;
}

/// Returns the middle of the [edges]: the median of the middles between two opposite edges.
ImagePoint _middleOf(List<ImagePoint?> edges) {
  const half = _directions ~/ 2;
  final middles = [
    for (var i = 0; i < half; i++)
      if ((edges[i], edges[i + half]) case (final a?, final b?)) (x: (a.x + b.x) / 2, y: (a.y + b.y) / 2),
  ];
  return (
    x: medianOf(.fromList([for (final p in middles) p.x])),
    y: medianOf(.fromList([for (final p in middles) p.y])),
  );
}

/// Returns the outer edge of the rings in each direction.
///
/// Returns `null` if the edges are not visible at the two sides of [center] in sufficient directions. Most centers are not
/// correct, so the function stops as early as possible.
List<ImagePoint?>? _edgesAround(GrayView gray, ImagePoint center, {required double module}) {
  const half = _directions ~/ 2;
  final edges = List<ImagePoint?>.filled(_directions, null);
  var missing = 0;
  for (var step = 0; step < half; step++) {
    // Do not go around the center in order. Directions that are far from each other show an error earlier.
    final i = step * _directionStep % half;
    edges[i] = _outerEdge(gray, center, 2 * math.pi * i / _directions, module: module);
    edges[i + half] = _outerEdge(gray, center, 2 * math.pi * (i + half) / _directions, module: module);
    if (edges[i] == null || edges[i + half] == null) missing++;
    if (half - missing < _minVisible * half) return null;
  }
  return edges;
}

/// Returns the outer edge of the largest ring in the direction [angle], or `null` if it is not visible.
ImagePoint? _outerEdge(GrayView gray, ImagePoint center, double angle, {required double module}) {
  final (dx, dy) = (math.cos(angle), math.sin(angle));
  // A tilt makes the rings thinner in one direction, so the first size is only approximate.
  final reach = 2.2 * kMaxiRings.last * module;
  final step = math.max(0.25, module / 12);
  double read(int i) => gray.at(center.x + i * step * dx, center.y + i * step * dy);
  final values = Float64List((reach / step).ceil());
  final near = (module * kMaxiRings.last / 2 / step).ceil().clamp(1, values.length);
  var (dark, light) = (double.infinity, 0.0);
  for (var i = 0; i < near; i++) {
    final value = values[i] = read(i);
    if (value < dark) dark = value;
    if (value > light) light = value;
  }
  if (light - dark < _minContrast) return null;
  for (var i = near; i < values.length; i++) {
    values[i] = read(i);
  }
  final position = _crossingIn(values, (dark + light) / 2);
  if (position == null) return null;
  return (x: center.x + position * step * dx, y: center.y + position * step * dy);
}

/// Returns the position at which the [values] cross [middle] for the last edge of the rings.
///
/// Returns `null` if the other edges are not at the correct distances.
double? _crossingIn(Float64List values, double middle) {
  final edges = <double>[];
  for (var i = 1; i < values.length && edges.length < kMaxiRings.length; i++) {
    if (values[i] < middle == values[i - 1] < middle) continue;
    edges.add(i - 1 + (values[i - 1] - middle) / (values[i - 1] - values[i]));
  }
  if (edges.length < kMaxiRings.length) return null;
  final module = edges.last / kMaxiRings.last;
  for (final (i, edge) in edges.indexed) {
    if ((edge / module - kMaxiRings[i]).abs() > _maxShift) return null;
  }
  return edges.last;
}

/// Returns the transform that makes a circle to an ellipse through the [edges], or `null` if there is none.
///
/// The ellipse is `a x² + 2 b x y + c y² = 1`. A point that is far from the first ellipse has no effect on the second.
RingShape? _shapeOf(ImagePoint center, List<ImagePoint> edges) {
  final points = [for (final (:x, :y) in edges) (x: x - center.x, y: y - center.y)];
  final first = _ellipseOf(points);
  if (first == null) return null;
  double valueAt(ImagePoint p) => first.a * p.x * p.x + 2 * first.b * p.x * p.y + first.c * p.y * p.y;
  final good = [
    for (final point in points)
      if ((valueAt(point) - 1).abs() < 0.25) point,
  ];
  if (good.length < _minVisible * _directions) return null;
  final ellipse = _ellipseOf(good);
  if (ellipse == null) return null;
  final (:a, :b, :c) = ellipse;
  // The inverse of the square root of a symmetric matrix with 2 rows.
  final root = math.sqrt(a * c - b * b);
  final trace = math.sqrt(a + c + 2 * root);
  final factor = 1 / (root * trace * kMaxiRings.last);
  return RingShape(center, xx: (c + root) * factor, xy: -b * factor, yx: -b * factor, yy: (a + root) * factor);
}

/// Returns the ellipse with the smallest sum of the squares of the differences, or `null` if the points give none.
({double a, double b, double c})? _ellipseOf(List<ImagePoint> points) {
  final rows = [
    for (final (:x, :y) in points)
      // Divide by the distance, so that all the points are equally important.
      if (x * x + y * y case final square) [x * x / square, 2 * x * y / square, y * y / square, 1 / square],
  ];
  double sum(int i, int k) => rows.fold(0, (total, row) => total + row[i] * row[k]);
  final m = [
    for (var i = 0; i < 3; i++) [for (var k = 0; k < 4; k++) sum(i, k)],
  ];
  double minor(int p, int q, int r) =>
      m[0][p] * (m[1][q] * m[2][r] - m[1][r] * m[2][q]) -
      m[0][q] * (m[1][p] * m[2][r] - m[1][r] * m[2][p]) +
      m[0][r] * (m[1][p] * m[2][q] - m[1][q] * m[2][p]);
  final base = minor(0, 1, 2);
  if (base.abs() < 1e-9) return null;
  final (a, b, c) = (minor(3, 1, 2) / base, minor(0, 3, 2) / base, minor(0, 1, 3) / base);
  return a > 0 && a * c > b * b ? (a: a, b: b, c: c) : null;
}
