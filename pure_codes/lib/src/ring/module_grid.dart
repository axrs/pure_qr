import 'package:pure_codes/src/core/image_point.dart';
import 'package:pure_codes/src/ring/ring_frame.dart';

/// Moves a position in the code to a position in the image.
///
/// The frame can be the outer edge of the first ring (`inset` 0) or of the second ring (`inset` 1).
final class ModuleGrid {
  /// Creates the grid of a code with [size] modules, for a [frame] in the image.
  ModuleGrid({
    required this.frame,
    required this.size,
    required this.inset,
    required this.isInverted,
    this.orientation = 0,
  });

  /// The outer edge of a ring.
  final RingFrame frame;

  /// The number of modules on a side.
  final int size;

  /// The number of rings outside the frame.
  final int inset;

  /// `true` if the code is light on a dark background.
  final bool isInverted;

  /// The sign of the brightness: -1 for a light code on a dark background, and 1 for a normal code.
  int get sign => isInverted ? -1 : 1;

  /// The orientation of the code, as in `headerIndexOf`.
  final int orientation;

  late final ImagePoint _origin = kUnitCorners[_cornerInImage(0)];
  late final ImagePoint _right = kUnitCorners[_cornerInImage(1)];
  late final ImagePoint _down = kUnitCorners[_cornerInImage(3)];

  /// Returns the index in the image of the corner [corner] of the code.
  int _cornerInImage(int corner) => (orientation >= 4 ? -corner - orientation : corner - orientation) & 3;

  /// Returns the same grid with a different [frame].
  ModuleGrid withFrame(RingFrame frame) =>
      .new(frame: frame, size: size, inset: inset, isInverted: isInverted, orientation: orientation);

  /// Returns the same grid in a different [orientation].
  ModuleGrid turned(int orientation) =>
      .new(frame: frame, size: size, inset: inset, isInverted: isInverted, orientation: orientation);

  /// Returns the position in the image of the position ([u], [v]) in the code, in modules.
  ImagePoint pointAt(double u, double v) {
    final span = size - 2 * inset;
    final (s, t) = ((u - inset) / span, (v - inset) / span);
    return frame.pointAt((
      x: _origin.x + s * (_right.x - _origin.x) + t * (_down.x - _origin.x),
      y: _origin.y + s * (_right.y - _origin.y) + t * (_down.y - _origin.y),
    ));
  }

  /// The approximate side of a module in pixels.
  late final double moduleSide =
      distanceBetween(pointAt(0, 0), pointAt(size.toDouble(), size.toDouble())) / (size * 1.4142);
}
