import 'dart:math' as math;

import 'package:pure_codes/src/core/bitmap.dart';
import 'package:pure_codes/src/core/curve_fit.dart';
import 'package:pure_codes/src/core/gray_view.dart';
import 'package:pure_codes/src/core/image_point.dart';
import 'package:pure_codes/src/core/perspective.dart';
import 'package:pure_codes/src/core/quad.dart';

/// The corners of a square with the side 1, clockwise.
const kUnitCorners = <ImagePoint>[(x: 0, y: 0), (x: 1, y: 0), (x: 1, y: 1), (x: 0, y: 1)];

/// The number of positions on a side where the decoder measures the edge.
const _samplesPerSide = 40;

/// The largest distance between the edge and the outline, as a part of the side. Paper on a bottle bends the edge.
const _maxDepth = 0.2;

/// The movements that [RingFrame.drifted] tries. The header can be read if the movement is wrong by a third of a module.
const _drifts = [-0.02, 0.02, -0.04, 0.04, -0.06, 0.06, -0.08, 0.08, -0.1, 0.1];

/// The outer edge of a ring in the image: four corners, and the curve of each side.
final class RingFrame {
  /// Creates a frame. The sides are straight lines if [_curves] is `null`.
  RingFrame(this.corners, [this._curves, this._drift = (x: 0, y: 0)])
    : _transform = perspectiveOf(from: corners, to: kUnitCorners);

  /// The corners in the image, clockwise.
  final Quad corners;

  /// The distance of each side from the straight line between the corners. A positive distance is outside.
  ///
  /// The position on the side goes from 0 to 1.
  final List<Curve>? _curves;

  /// The movement of the middle of the sides along the sides, as a part of the side.
  final ImagePoint _drift;

  final Perspective _transform;

  /// The length of the shortest side, in pixels.
  late final double shortSide = [
    for (var i = 0; i < 4; i++) distanceBetween(corners[i], corners[(i + 1) % 4]),
  ].reduce(math.min);

  /// The largest distance between a side and its straight line, in pixels.
  double get bend => [
    for (final curve in _curves ?? const <Curve>[])
      for (final x in const [0.25, 0.5, 0.75]) valueOf(curve, x).abs(),
  ].fold(0, math.max);

  /// The same frame, but the middle of the bent sides moves along the side in some steps.
  ///
  /// If the camera sees a cylinder from the side, one half of the paper looks shorter than the other half. The edge of the
  /// ring does not show this.
  Iterable<RingFrame> get drifted {
    double bendOf(int side) => valueOf(_curves?[side] ?? const [0], 0.5).abs();
    final isHorizontal = bendOf(0) + bendOf(2) > bendOf(1) + bendOf(3);
    return [
      for (final drift in _drifts) RingFrame(corners, _curves, isHorizontal ? (x: drift, y: 0) : (x: 0, y: drift)),
    ];
  }

  /// Returns the position in the image of [position], where the frame is a square with the side 1.
  ///
  /// The curves of two opposite sides have the most effect near them, and half of it in the middle.
  ImagePoint pointAt(ImagePoint position) {
    final u = position.x + _drift.x * 4 * position.x * (1 - position.x);
    final v = position.y + _drift.y * 4 * position.y * (1 - position.y);
    final flat = project(_transform, (x: u, y: v));
    final curves = _curves;
    if (curves == null) return flat;
    final top = (1 - v) * valueOf(curves[0], _positions[0].at(u));
    final right = u * valueOf(curves[1], _positions[1].at(v));
    final bottom = v * valueOf(curves[2], _positions[2].at(u));
    final left = (1 - u) * valueOf(curves[3], _positions[3].at(v));
    final [a, b, c, d] = _outward;
    return (
      x: flat.x + a.x * top + b.x * right + c.x * bottom + d.x * left,
      y: flat.y + a.y * top + b.y * right + c.y * bottom + d.y * left,
    );
  }

  late final List<_Side> _sides = [for (var i = 0; i < 4; i++) _Side.of(corners, i)];

  late final List<ImagePoint> _outward = [for (final side in _sides) side.outward];

  /// The position on each side for a part of the side in the square. See [_partOf].
  late final List<_SidePosition> _positions = [for (var i = 0; i < 4; i++) _partOf(_transform, i, _sides[i])];
}

/// The position on a side, from 0 to 1, as a fraction whose two parts are linear.
final class _SidePosition {
  const _SidePosition({
    required this._factor,
    required this._constant,
    required this._divisorFactor,
    required this._divisorConstant,
  });

  final double _factor;
  final double _constant;
  final double _divisorFactor;
  final double _divisorConstant;

  @pragma('vm:prefer-inline')
  double at(double part) => (_factor * part + _constant) / (_divisorFactor * part + _divisorConstant);
}

/// Returns the position on [side] for the points of the side [index] of the square that [transform] moves to the image.
_SidePosition _partOf(Perspective transform, int index, _Side side) {
  final isHorizontal = index.isEven;
  // The other coordinate is 0 at the top and at the left, and 1 at the right and at the bottom.
  final fixed = index == 1 || index == 2 ? 1.0 : 0.0;
  final Perspective(:a, :b, :c, :d, :e, :f, :g, :h, :i) = transform;
  final (stepX, stepY, step) = isHorizontal ? (a, d, g) : (b, e, h);
  final (x, y, divisor) = isHorizontal
      ? (b * fixed + c, e * fixed + f, h * fixed + i)
      : (a * fixed + c, d * fixed + f, g * fixed + i);
  final (:along, :offset) = side.position;
  return _SidePosition(
    factor: along.x * stepX + along.y * stepY - offset * step,
    constant: along.x * x + along.y * y - offset * divisor,
    divisorFactor: step,
    divisorConstant: divisor,
  );
}

/// The largest median distance between the edge and its line, as a part of the side. For noise, it is much larger.
const _maxRoughness = 0.004;

/// The measured edge of a ring, on the four sides of its outline.
final class RingEdges {
  /// Measures the edge of the ring with the color [isDark] near [_outline], with parts of a pixel.
  RingEdges(this._outline, {required this.isDark, required Bitmap bitmap, required GrayView gray})
    : _samples = [
        for (var i = 0; i < 4; i++) _edgeOf(_Side.of(_outline, i), isDark: isDark, bitmap: bitmap, gray: gray),
      ];

  /// `true` if the ring is dark.
  final bool isDark;

  final Quad _outline;
  final List<List<Sample>> _samples;

  /// The frame with straight sides, or `null` if the sides are not straight or have too much damage.
  late final RingFrame? straight = _frameOf(degree: 1);

  /// The frame with bent sides, or `null` if the sides are not smooth or have too much damage.
  late final RingFrame? bent = _bentFrame();

  /// The first line for the samples of each side. It is the same for each degree.
  late final List<Curve?> _lines = [for (final samples in _samples) samples.length < 2 ? null : medianLineOf(samples)];

  RingFrame? _frameOf({required int degree}) {
    final corners = _cornersOf(_outline, degree: degree);
    return corners == null ? null : RingFrame(corners);
  }

  RingFrame? _bentFrame() {
    final corners = _cornersOf(_outline, degree: _bentDegree);
    if (corners == null) return null;
    final curves = [for (var i = 0; i < 4; i++) ?fitCurve(_samplesFor(corners, i), degree: _bentDegree)];
    return curves.length < 4 ? null : RingFrame(corners, curves);
  }

  /// Returns the samples of a side as distances from the line between two [corners].
  List<Sample> _samplesFor(Quad corners, int side) =>
      _moveTo(_Side.of(corners, side), _Side.of(_outline, side), _samples[side]);

  /// Returns the positions where the curves of the sides cross, near the corners of [guess].
  Quad? _cornersOf(Quad guess, {required int degree}) {
    final curves = <Curve>[];
    for (final (i, samples) in _samples.indexed) {
      final curve = fitCurve(samples, degree: degree, start: _lines[i]);
      if (curve == null) return null;
      if (medianErrorOf(curve, samples) > math.max(1, _maxRoughness * _Side.of(_outline, i).length)) return null;
      curves.add(curve);
    }
    var corners = guess;
    for (var round = 0; round < degree; round++) {
      final crossings = [for (var i = 0; i < 4; i++) _crossNear(corners[i], i, curves)].nonNulls.toList();
      if (crossings.length < 4) return null;
      corners = crossings;
    }
    return corners;
  }

  /// Returns the position where the tangents of two sides cross. The tangents are at the positions nearest to [corner].
  ImagePoint? _crossNear(ImagePoint corner, int index, List<Curve> curves) {
    (ImagePoint, ImagePoint) tangentOf(int i) {
      final side = _Side.of(_outline, i);
      final position = side.positionOf(corner).clamp(-0.1, 1.1);
      ImagePoint at(double x) => side.pointAt(x, valueOf(curves[i], x));
      return (at(position - 0.01), at(position + 0.01));
    }

    return crossingOf(tangentOf((index + 3) % 4), tangentOf(index));
  }
}

/// The degree of the curve of a bent side.
const _bentDegree = 3;

/// Returns the samples of an [edge] as distances from the line [to]. They were distances from the line [from].
List<Sample> _moveTo(_Side to, _Side from, List<Sample> edge) => [
  for (final (:x, :y) in edge)
    if (from.pointAt(x, y) case final point) (x: to.positionOf(point), y: to.distanceOf(point)),
];

/// A side of a quad.
final class _Side {
  _Side.of(Quad quad, int index) : _start = quad[index], _end = quad[(index + 1) % 4];

  final ImagePoint _start;
  final ImagePoint _end;

  late final double length = distanceBetween(_start, _end);

  /// The direction away from the quad, with the length 1.
  late final ImagePoint outward = (x: (_end.y - _start.y) / length, y: (_start.x - _end.x) / length);

  /// Returns the point at a [position] from 0 to 1, with a [distance] in pixels to the outside.
  ImagePoint pointAt(double position, double distance) => (
    x: _start.x + (_end.x - _start.x) * position + outward.x * distance,
    y: _start.y + (_end.y - _start.y) * position + outward.y * distance,
  );

  /// The position of a point is its product with `along`, minus `offset`.
  late final ({ImagePoint along, double offset}) position = () {
    final square = length * length;
    final along = (x: (_end.x - _start.x) / square, y: (_end.y - _start.y) / square);
    return (along: along, offset: along.x * _start.x + along.y * _start.y);
  }();

  double positionOf(ImagePoint point) =>
      ((point.x - _start.x) * (_end.x - _start.x) + (point.y - _start.y) * (_end.y - _start.y)) / (length * length);

  double distanceOf(ImagePoint point) => (point.x - _start.x) * outward.x + (point.y - _start.y) * outward.y;
}

/// Measures the distance between the line [side] and the edge of the ring.
List<Sample> _edgeOf(_Side side, {required bool isDark, required Bitmap bitmap, required GrayView gray}) {
  final samples = <Sample>[];
  for (var i = 0; i < _samplesPerSide; i++) {
    final position = (i + 0.5) / _samplesPerSide;
    final rough = _firstPixel(side, position, isDark: isDark, bitmap: bitmap);
    if (rough == null) continue;
    samples.add((x: position, y: _sharpen(side, position, rough: rough, sign: isDark ? 1 : -1, gray: gray)));
  }
  return samples;
}

/// Goes from the outside to the inside, and returns the distance of the first pixel with the color of the ring.
double? _firstPixel(_Side side, double position, {required bool isDark, required Bitmap bitmap}) {
  for (var distance = 1.0; distance > -_maxDepth * side.length; distance -= 0.5) {
    final (:x, :y) = side.pointAt(position, distance);
    final (column, row) = (x.floor(), y.floor());
    if (!bitmap.isInside(x: column, y: row)) continue;
    if (bitmap.get(x: column, y: row) == isDark) return distance;
  }
  return null;
}

/// Returns the position of the edge near [rough]: the middle of the change of the brightness.
///
/// The [sign] is 1 if the outside is brighter, and -1 if it is darker.
double _sharpen(_Side side, double position, {required double rough, required int sign, required GrayView gray}) {
  var (sum, moment) = (0.0, 0.0);
  var before = double.nan;
  for (var distance = rough - 1.75; distance <= rough + 1.75; distance += 0.5) {
    final (:x, :y) = side.pointAt(position, distance);
    final value = gray.at(x, y);
    final change = sign * (value - before);
    before = value;
    if (!(change > 0)) continue;
    sum += change;
    moment += change * (distance - 0.25);
  }
  return sum < 4 ? rough : moment / sum;
}
