import 'dart:math' as math;

import 'package:pure_qr/src/drawing.dart';
import 'package:pure_qr/src/shape_paths.dart';

/// Draws shapes around a point, with its own unit of length.
///
/// The y axis goes down. Each angle is in degrees, clockwise from the right. Each shape goes clockwise, so that two
/// shapes on the same area do not make a hole.
final class ShapePen {
  /// Creates a pen that adds to a builder, around a point of the drawing, with a unit of `scale` modules.
  ShapePen(this._builder, {required double x, required double y, this._scale = 1}) : _left = x, _top = y;

  final PathBuilder _builder;
  final double _left;
  final double _top;
  final double _scale;

  ShapePoint _at((double, double) point) => (x: _left + point.$1 * _scale, y: _top + point.$2 * _scale);

  /// Returns a pen around the point ([x], [y]) of this pen. Its unit is [scale] units of this pen.
  ShapePen moved(double x, double y, {double scale = 1}) {
    final point = _at((x, y));
    return .new(_builder, x: point.x, y: point.y, scale: _scale * scale);
  }

  /// Adds a rectangle with round corners of radius [r]. If [hole] is `true`, the rectangle removes an area.
  void rect(double left, double top, {required double width, required double height, double r = 0, bool hole = false}) {
    final (point, radius) = (_at((left, top)), r * _scale);
    _builder.rect(
      x: point.x,
      y: point.y,
      width: width * _scale,
      height: height * _scale,
      corners: (radius, radius, radius, radius),
      hole: hole,
    );
  }

  /// Adds a circle of radius [r]. If [hole] is `true`, the circle removes an area.
  void circle(double cx, double cy, {required double r, bool hole = false}) {
    final point = _at((cx, cy));
    _builder.circle(cx: point.x, cy: point.y, r: r * _scale, hole: hole);
  }

  /// Adds a circle of radius [r] around each of the [centers].
  void circles(List<(double, double)> centers, {required double r}) {
    for (final (x, y) in centers) {
      circle(x, y, r: r);
    }
  }

  /// Adds an ellipse with the radii [rx] and [ry], turned by [angle].
  void ellipse(double cx, double cy, {required double rx, required double ry, double angle = 0}) {
    final point = _at((cx, cy));
    _builder.ellipse(cx: point.x, cy: point.y, rx: rx * _scale, ry: ry * _scale, angle: angle * math.pi / 180);
  }

  /// Adds the part of an ellipse with no turn from [top] to [bottom], as the stripe of an egg.
  void band(
    double cx,
    double cy, {
    required double rx,
    required double ry,
    required double top,
    required double bottom,
  }) {
    double half(double y) => rx * math.sqrt(math.max(0, 1 - y * y / (ry * ry)));
    const steps = 6;
    final heights = [for (var i = 0; i <= steps; i++) top + (bottom - top) * i / steps];
    polygon([
      for (final y in heights) (cx + half(y), cy + y),
      for (final y in heights.reversed) (cx - half(y), cy + y),
    ]);
  }

  /// Adds a polygon. The points go clockwise.
  void polygon(List<(double, double)> points) => _builder.polygon([for (final point in points) _at(point)]);

  /// Adds a polygon that is the same on its left side and on its right side.
  ///
  /// The points [right] go down on the right side, from the middle to the middle.
  void mirrored(List<(double, double)> right) => polygon([
    ...right,
    for (final (x, y) in right.reversed)
      if (x != 0) (-x, y),
  ]);

  /// Adds a star with a number of [points].
  void star(double cx, double cy, {required double outer, required double inner, int points = 5}) {
    final point = _at((cx, cy));
    final corners = starPoints(cx: point.x, cy: point.y, outer: outer * _scale, inner: inner * _scale, points: points);
    addShape(_builder, corners);
  }

  /// Adds a straight stroke of a [width]. If [round] is `true`, its ends are round.
  void stroke((double, double) from, (double, double) to, {required double width, bool round = false}) {
    final (dx, dy) = (to.$1 - from.$1, to.$2 - from.$2);
    final length = math.sqrt(dx * dx + dy * dy);
    if (length == 0) return;
    final (nx, ny) = (dy / length * width / 2, -dx / length * width / 2);
    polygon([
      (from.$1 + nx, from.$2 + ny),
      (to.$1 + nx, to.$2 + ny),
      (to.$1 - nx, to.$2 - ny),
      (from.$1 - nx, from.$2 - ny),
    ]);
    if (!round) return;
    circle(from.$1, from.$2, r: width / 2);
    circle(to.$1, to.$2, r: width / 2);
  }

  /// Adds a part of a ring around ([cx], [cy]), from the angle [from] to the larger angle [to].
  void arc(
    double cx,
    double cy, {
    required double radius,
    required double width,
    required double from,
    required double to,
  }) {
    final steps = ((to - from) / 7.5).ceil();
    (double, double) at(int i, double r) {
      final angle = (from + (to - from) * i / steps) * math.pi / 180;
      return (cx + r * math.cos(angle), cy + r * math.sin(angle));
    }

    polygon([
      for (var i = 0; i <= steps; i++) at(i, radius + width / 2),
      for (var i = steps; i >= 0; i--) at(i, radius - width / 2),
    ]);
  }

  /// Adds a ring around (0, 0), from the radius [inner] to the radius [outer].
  void ring({double inner = 2.5, double outer = 3.5}) {
    circle(0, 0, r: outer);
    circle(0, 0, r: inner, hole: true);
  }

  /// Calls [draw] with a point at each of [count] angles on a circle of [radius] around (0, 0).
  ///
  /// The first angle is [start].
  static void around(
    int count, {
    required double radius,
    required void Function(double x, double y, double angle) draw,
    double start = 0,
  }) {
    for (var i = 0; i < count; i++) {
      final angle = start + 360 * i / count;
      final radians = angle * math.pi / 180;
      draw(radius * math.cos(radians), radius * math.sin(radians), angle);
    }
  }
}
