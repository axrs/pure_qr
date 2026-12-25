import 'dart:typed_data';

import 'package:pure_codes/src/core/gray_view.dart';
import 'package:pure_codes/src/core/image_point.dart';
import 'package:pure_codes/src/core/module_map.dart';
import 'package:pure_codes/src/core/quad.dart';

/// The number of orientations of a code: 4 turns, and the same turns of a mirrored code.
const kAztecOrientations = 8;

/// Moves a position in an Aztec code to a position in the image. The center of the code is (0, 0).
final class AztecGrid {
  /// Creates a grid from the [corners] of a square around the center. Its sides have a distance of [reach] modules.
  AztecGrid(this.corners, {required this.reach})
    : map = ModuleMap(
        corners: corners,
        modules: [(x: -reach, y: -reach), (x: reach, y: -reach), (x: reach, y: reach), (x: -reach, y: reach)],
      );

  /// The corners of the square in the image, clockwise from the top left corner of the code.
  final Quad corners;

  /// The distance from the center to a side of the square, in modules.
  final double reach;

  /// Moves a position in the code to a position in the image.
  final ModuleMap map;

  /// Returns the position in the image of a position in the code, in modules from the center.
  ImagePoint pointAt(double x, double y) => map.pointAt(x, y);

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
  double get moduleSide => map.moduleSide;

  /// Returns the brightness of each module of a code with [size] modules on a side, row by row.
  Float32List read(GrayView gray, {required int size}) {
    final center = size ~/ 2;
    return .fromList([
      for (var y = -center; y <= center; y++)
        for (var x = -center; x <= center; x++) map.averageAt(gray, x.toDouble(), y.toDouble()),
    ]);
  }

  /// Returns the brightness at a position in the code.
  double brightnessAt(GrayView gray, double x, double y) => map.brightnessAt(gray, x, y);
}
