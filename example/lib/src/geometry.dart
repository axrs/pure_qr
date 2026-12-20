import 'dart:math' as math;
import 'dart:ui';

import 'package:pure_qr/pure_qr.dart' hide Point, Size;

/// The distance from the center of a finder pattern to the edge of the code, in modules.
const _finderToEdge = 3.5;

/// Returns the four corners of the code of [result] in the frame: top left, top right, bottom right, bottom left.
///
/// The points of a result are the centers of the finder patterns and the fourth corner. The function moves each point
/// out by 3.5 modules along the two sides of the code, so the box turns with the code.
List<Offset> cornersOf(QrDecodeResult result) {
  final points = [for (final point in result.points) Offset(point.x, point.y)];
  if (points.length < 4) return _boundsCorners(result.bounds);
  final across = _unit(points[1] - points[0]);
  final down = _unit(points[3] - points[0]);
  final out = result.moduleSize * _finderToEdge;
  return [
    points[0] - (across + down) * out,
    points[1] + (across - down) * out,
    points[2] + (across + down) * out,
    points[3] + (down - across) * out,
  ];
}

List<Offset> _boundsCorners(QrBounds bounds) => [
  Offset(bounds.minX, bounds.minY),
  Offset(bounds.maxX, bounds.minY),
  Offset(bounds.maxX, bounds.maxY),
  Offset(bounds.minX, bounds.maxY),
];

Offset _unit(Offset vector) => vector.distance == 0 ? Offset.zero : vector / vector.distance;

/// Moves points of a camera frame to the preview, which shows the frame upright.
class FrameToPreview {
  /// Creates the transform for a frame of [frameSize] pixels, which the camera turned by [rotation] degrees, on a
  /// preview of [previewSize].
  const FrameToPreview({required this.frameSize, required this.rotation, required this.previewSize});

  /// The size of the frame, as the camera gives it.
  final Size frameSize;

  /// The clockwise angle that makes the frame upright: 0, 90, 180 or 270 degrees.
  final int rotation;

  /// The size of the preview.
  final Size previewSize;

  /// The size of the frame after the turn.
  Size get uprightSize => rotation % 180 == 0 ? frameSize : frameSize.flipped;

  /// Returns the position of [point] of the frame in the preview.
  Offset map(Offset point) {
    final (width, height) = (frameSize.width, frameSize.height);
    final upright = switch (rotation % 360) {
      90 => Offset(height - point.dy, point.dx),
      180 => Offset(width - point.dx, height - point.dy),
      270 => Offset(point.dy, width - point.dx),
      _ => point,
    };
    final scale = previewSize.width / uprightSize.width;
    return upright * scale;
  }

  /// Returns the angle of the line from [from] to [to], in radians.
  static double angleOf(Offset from, Offset to) => math.atan2(to.dy - from.dy, to.dx - from.dx);
}
