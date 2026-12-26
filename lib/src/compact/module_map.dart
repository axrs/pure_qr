import 'package:pure_qr/src/compact/gray_view.dart';
import 'package:pure_qr/src/image_point.dart';
import 'package:pure_qr/src/perspective.dart';

/// The distance from the center of a module to the other positions that [ModuleMap.averageAt] reads, in modules.
const _spread = 0.2;

/// Moves a position in a flat code, in modules, to a position in the image.
final class ModuleMap {
  /// Creates the map that moves the four points [modules] to the four points [corners] of the image.
  ModuleMap({required this.corners, required this.modules}) : _transform = perspectiveOf(from: corners, to: modules);

  /// The points in the image.
  final List<ImagePoint> corners;

  /// The same points in the code, in modules.
  final List<ImagePoint> modules;

  final Perspective _transform;

  /// Returns the position in the image of the position ([x], [y]) in the code.
  ImagePoint pointAt(double x, double y) => project(_transform, (x: x, y: y));

  /// Returns the brightness at a position in the code.
  double brightnessAt(GrayView gray, double x, double y) {
    final point = pointAt(x, y);
    return gray.at(point.x, point.y);
  }

  /// Returns the average brightness of 5 positions in the module in the column [x] and the row [y].
  double averageAt(GrayView gray, int x, int y) {
    final (u, v) = (x + 0.5, y + 0.5);
    return (brightnessAt(gray, u, v) +
            brightnessAt(gray, u + _spread, v) +
            brightnessAt(gray, u - _spread, v) +
            brightnessAt(gray, u, v + _spread) +
            brightnessAt(gray, u, v - _spread)) /
        5;
  }
}
