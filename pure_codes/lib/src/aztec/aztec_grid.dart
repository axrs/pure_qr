import 'dart:typed_data';

import 'package:pure_codes/src/core/gray_view.dart';
import 'package:pure_codes/src/core/image_point.dart';
import 'package:pure_codes/src/core/perspective.dart';
import 'package:pure_codes/src/core/quad.dart';

/// The number of orientations of a code: 4 turns, and the same turns of a mirrored code.
const kAztecOrientations = 8;

/// The distance from the center of a module to the other positions that the grid reads, in modules.
const _spread = 0.22;

/// Moves a position in an Aztec code to a position in the image. The center of the code is (0, 0).
final class AztecGrid {
  /// Creates a grid from the [corners] of a square around the center. Its sides have a distance of [reach] modules.
  AztecGrid(this.corners, {required this.reach})
    : _transform = perspectiveOf(
        from: corners,
        to: [(x: -reach, y: -reach), (x: reach, y: -reach), (x: reach, y: reach), (x: -reach, y: reach)],
      );

  /// The corners of the square in the image, clockwise from the top left corner of the code.
  final Quad corners;

  /// The distance from the center to a side of the square, in modules.
  final double reach;

  final Perspective _transform;

  /// Returns the position in the image of a position in the code, in modules from the center.
  ImagePoint pointAt(double x, double y) => project(_transform, (x: x, y: y));

  /// The corners in the image of a square with another [reach].
  Quad squareOf(double reach) => [
    pointAt(-reach, -reach),
    pointAt(reach, -reach),
    pointAt(reach, reach),
    pointAt(-reach, reach),
  ];

  /// Returns the same grid with the corners of a square with another [reach].
  AztecGrid reaching(double reach) => AztecGrid(squareOf(reach), reach: reach);

  /// Returns the grid in a different [orientation]. From 4, the code is mirrored.
  AztecGrid turned(int orientation) => AztecGrid([
    for (var i = 0; i < 4; i++) corners[(orientation >= 4 ? orientation - i : orientation + i) & 3],
  ], reach: reach);

  /// The side of a module near the center, in pixels.
  late final double moduleSide = distanceBetween(pointAt(-1, -1), pointAt(1, 1)) / 2.8284;

  /// Returns the brightness of each module of a code with [size] modules on a side, row by row.
  Float32List read(GrayView gray, {required int size}) {
    final center = size ~/ 2;
    return .fromList([
      for (var y = -center; y <= center; y++)
        for (var x = -center; x <= center; x++) _average(gray, x.toDouble(), y.toDouble()),
    ]);
  }

  double _average(GrayView gray, double x, double y) =>
      (brightnessAt(gray, x, y) +
          brightnessAt(gray, x + _spread, y) +
          brightnessAt(gray, x - _spread, y) +
          brightnessAt(gray, x, y + _spread) +
          brightnessAt(gray, x, y - _spread)) /
      5;

  /// Returns the brightness at a position in the code.
  double brightnessAt(GrayView gray, double x, double y) {
    final point = pointAt(x, y);
    return gray.at(point.x, point.y);
  }
}
