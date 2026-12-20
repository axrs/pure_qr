import 'dart:math' as math;

import 'package:pure_qr/src/bounds.dart';
import 'package:pure_qr/src/detector.dart';
import 'package:pure_qr/src/image_point.dart';

/// The position of a code in the image, from its finder patterns.
final class CodeFrame {
  const CodeFrame._({required this.size, required this._origin, required this._right, required this._down});

  /// Creates the frame of [code].
  factory CodeFrame.of(DetectedCode code) {
    final [topLeft, topRight, _, bottomLeft] = [for (final point in code.points) centerOf(point)];
    final size = code.bits.height;
    final distance = size - 2 * kFinderCenter;
    return ._(
      size: size,
      origin: topLeft,
      right: (x: (topRight.x - topLeft.x) / distance, y: (topRight.y - topLeft.y) / distance),
      down: (x: (bottomLeft.x - topLeft.x) / distance, y: (bottomLeft.y - topLeft.y) / distance),
    );
  }

  /// The number of modules on a side.
  final int size;

  final ImagePoint _origin;

  /// The step in the image to the next module in the row.
  final ImagePoint _right;

  /// The step in the image to the next module in the column.
  final ImagePoint _down;

  /// The average size of a module, in pixels.
  double get moduleSize =>
      (math.sqrt(_right.x * _right.x + _right.y * _right.y) + math.sqrt(_down.x * _down.x + _down.y * _down.y)) / 2.0;

  /// The smallest rectangle in the image that has all the corners of the code.
  QrBounds get bounds {
    final side = size.toDouble();
    final corners = [
      for (final (u, v) in [(0.0, 0.0), (side, 0.0), (0.0, side), (side, side)]) locate(u, v),
    ];
    final xs = corners.map((corner) => corner.x);
    final ys = corners.map((corner) => corner.y);
    return QrBounds(
      minX: xs.reduce(math.min),
      minY: ys.reduce(math.min),
      maxX: xs.reduce(math.max),
      maxY: ys.reduce(math.max),
    );
  }

  /// Returns `true` if [point] of the image is in the code.
  bool contains(ImagePoint point) {
    final x = point.x - _origin.x;
    final y = point.y - _origin.y;
    final area = _right.x * _down.y - _right.y * _down.x;
    final u = (x * _down.y - y * _down.x) / area + kFinderCenter;
    final v = (y * _right.x - x * _right.y) / area + kFinderCenter;
    return u >= 0 && u <= size && v >= 0 && v <= size;
  }

  /// Returns the position in the image of the module position ([u], [v]).
  ImagePoint locate(double u, double v) => (
    x: _origin.x + (u - kFinderCenter) * _right.x + (v - kFinderCenter) * _down.x,
    y: _origin.y + (u - kFinderCenter) * _right.y + (v - kFinderCenter) * _down.y,
  );
}
