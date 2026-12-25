import 'package:pure_codes/src/core/gray_view.dart';
import 'package:pure_codes/src/core/image_point.dart';
import 'package:pure_codes/src/core/perspective.dart';
import 'package:pure_codes/src/core/quad.dart';

/// The distance from the center of a module to the other positions that [ModuleMap.averageAt] reads, in modules.
const _spread = 0.22;

/// Moves a position in a flat code, in modules, to a position in the image.
final class ModuleMap {
  /// Creates the map that moves the four points [modules] to the four points [corners] of the image.
  ModuleMap({required this.corners, required this.modules}) : _transform = perspectiveOf(from: corners, to: modules);

  /// The points in the image, clockwise in the code.
  final Quad corners;

  /// The same points in the code, in modules.
  final Quad modules;

  final Perspective _transform;

  /// Returns the position in the image of the position ([x], [y]) in the code.
  ImagePoint pointAt(double x, double y) => project(_transform, (x: x, y: y));

  /// The side of a module in the middle of the points, in pixels.
  late final double moduleSide = () {
    final (:x, :y) = middleOf(modules);
    return distanceBetween(pointAt(x - 1, y - 1), pointAt(x + 1, y + 1)) / 2.8284;
  }();

  /// Returns the brightness at a position in the code.
  double brightnessAt(GrayView gray, double x, double y) {
    final point = pointAt(x, y);
    return gray.at(point.x, point.y);
  }

  /// Returns the average brightness of 5 positions in the module whose center is ([x], [y]).
  double averageAt(GrayView gray, double x, double y) =>
      (brightnessAt(gray, x, y) +
          brightnessAt(gray, x + _spread, y) +
          brightnessAt(gray, x - _spread, y) +
          brightnessAt(gray, x, y + _spread) +
          brightnessAt(gray, x, y - _spread)) /
      5;
}
