import 'dart:math' as math;

import 'package:pure_qr/src/compact/compact_layout.dart';
import 'package:pure_qr/src/compact/gray_view.dart';
import 'package:pure_qr/src/compact/module_map.dart';
import 'package:pure_qr/src/image_point.dart';

/// The number of directions in which the finder looks for the edge of a pattern.
const _directions = 64;

/// The distances from the center to the three edges of a pattern, in modules, for a horizontal line.
const _edges = [1.5, 2.5, 3.5];

/// The largest difference between an edge and its correct position, as a part of the distance of the last edge.
const _maxShift = 0.11;

/// The largest distance to the last edge, in modules. It is 4.95 to a corner, and a tilt makes it larger.
const _reach = 8.0;

/// The smallest difference between the dark and the light modules.
const _minContrast = 12;

/// The smallest number of edges on each side of a pattern.
const _minEdges = 5;

/// The points of the edge in this part of a side, near its ends, do not give its line. A blur makes the corners round.
const _endPart = 0.12;

/// Returns the map of the finder pattern with the center [center], or `null` if there is no pattern.
///
/// The pattern does not show the turn of the code, so this is one of the 8 possible maps.
ModuleMap? mapFinder(GrayView gray, ImagePoint center, {required double moduleSize}) {
  final points = [
    for (var i = 0; i < _directions; i++)
      ?_edgeAt(gray, center, angle: 2 * math.pi * i / _directions, moduleSize: moduleSize),
  ];
  if (points.length < 4 * _minEdges) return null;
  final corners = _cornersOf(points, center);
  final sides = [for (var i = 0; i < 4; i++) _lineOf(points, corners[i], corners[(i + 1) % 4])];
  final exact = [
    for (var i = 0; i < 4; i++)
      if ((sides[(i + 3) % 4], sides[i]) case (final before?, final after?)) ?_crossingOf(before, after),
  ];
  if (exact.length < 4) return null;
  final side = kFinderSide.toDouble();
  return ModuleMap(corners: exact, modules: [(x: 0, y: 0), (x: side, y: 0), (x: side, y: side), (x: 0, y: side)]);
}

/// Returns the 8 maps for the turns of the code and for the code in a mirror.
Iterable<ModuleMap> turnsOf(ModuleMap map) sync* {
  final ModuleMap(:corners, :modules) = map;
  for (final order in [corners, corners.reversed.toList()]) {
    for (var i = 0; i < 4; i++) {
      yield ModuleMap(corners: [for (var k = 0; k < 4; k++) order[(i + k) % 4]], modules: modules);
    }
  }
}

/// Returns the outer edge of the pattern in the direction [angle].
ImagePoint? _edgeAt(GrayView gray, ImagePoint center, {required double angle, required double moduleSize}) {
  final (dx, dy) = (math.cos(angle), math.sin(angle));
  final step = math.max(0.25, moduleSize / 10);
  final values = [
    for (var distance = 0.0; distance < _reach * moduleSize; distance += step)
      gray.at(center.x + distance * dx, center.y + distance * dy),
  ];
  final near = values.take((3 * moduleSize / step).ceil());
  final (dark, light) = (near.reduce(math.min), near.reduce(math.max));
  final position = light - dark < _minContrast ? null : _lastEdgeOf(values, (dark + light) / 2);
  if (position == null) return null;
  return (x: center.x + position * step * dx, y: center.y + position * step * dy);
}

/// Returns the position of the third edge, or `null` if the edges are not those of a pattern.
double? _lastEdgeOf(List<double> values, double middle) {
  final edges = <double>[];
  for (var i = 1; i < values.length && edges.length < _edges.length; i++) {
    if (values[i] < middle == values[i - 1] < middle) continue;
    edges.add(i - 1 + (values[i - 1] - middle) / (values[i - 1] - values[i]));
  }
  if (edges.length < _edges.length) return null;
  for (final (i, edge) in edges.indexed) {
    if ((edge / edges.last - _edges[i] / _edges.last).abs() > _maxShift) return null;
  }
  return edges.last;
}

/// Returns the approximate corners.
///
/// Two of them are far from the center on opposite sides. The other two are far from the line through the first two.
List<ImagePoint> _cornersOf(List<ImagePoint> points, ImagePoint center) {
  ImagePoint farthest(double Function(ImagePoint point) distanceOf) =>
      points.reduce((a, b) => distanceOf(b) > distanceOf(a) ? b : a);
  final first = farthest((point) => distanceBetween(point, center));
  final third = farthest((point) => distanceBetween(point, first));
  double sideOf(ImagePoint point) =>
      (third.x - first.x) * (point.y - first.y) - (third.y - first.y) * (point.x - first.x);
  return [first, farthest(sideOf), third, farthest((point) => -sideOf(point))];
}

/// A line through a point, in a direction with the length 1.
typedef _Line = ({ImagePoint point, double dx, double dy});

/// Returns the line with the smallest distances from the points between the corners [a] and [b].
_Line? _lineOf(List<ImagePoint> points, ImagePoint a, ImagePoint b) {
  final length = distanceBetween(a, b);
  final (dx, dy) = ((b.x - a.x) / length, (b.y - a.y) / length);
  final own = [
    for (final point in points)
      if (((point.x - a.x) * dx + (point.y - a.y) * dy) / length case final along)
        if (along > _endPart && along < 1 - _endPart)
          if (((point.y - a.y) * dx - (point.x - a.x) * dy).abs() < 0.12 * length) point,
  ];
  if (own.length < _minEdges) return null;
  final middle = (x: _averageOf([for (final p in own) p.x]), y: _averageOf([for (final p in own) p.y]));
  final xx = _averageOf([for (final p in own) (p.x - middle.x) * (p.x - middle.x)]);
  final yy = _averageOf([for (final p in own) (p.y - middle.y) * (p.y - middle.y)]);
  final xy = _averageOf([for (final p in own) (p.x - middle.x) * (p.y - middle.y)]);
  final angle = math.atan2(2 * xy, xx - yy) / 2;
  return (point: middle, dx: math.cos(angle), dy: math.sin(angle));
}

double _averageOf(List<double> values) => values.reduce((a, b) => a + b) / values.length;

ImagePoint? _crossingOf(_Line a, _Line b) {
  final cross = a.dx * b.dy - a.dy * b.dx;
  if (cross.abs() < 0.05) return null;
  final along = ((b.point.x - a.point.x) * b.dy - (b.point.y - a.point.y) * b.dx) / cross;
  return (x: a.point.x + along * a.dx, y: a.point.y + along * a.dy);
}
