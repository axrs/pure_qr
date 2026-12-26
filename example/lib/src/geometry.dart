import 'dart:math' as math;
import 'dart:ui';

import 'package:pure_qr/pure_qr.dart';

/// The distance from the center of a finder pattern to the edge of the code, in modules.
const _finderToEdge = 3.5;

/// Returns the four corners of the code of [result] in the frame: top left, top right, bottom right, bottom left.
///
/// The function uses only the centers of the three finder patterns, as `QrDecodeResult.bounds` does. The other point of
/// a result can be the center of an alignment pattern or the fourth corner, and the result does not tell which.
List<Offset> cornersOf(QrDecodeResult result) {
  final points = [for (final point in result.points) Offset(point.x, point.y)];
  if (points.length < 4) return _boundsCorners(result.bounds);
  final distance = result.size - 2 * _finderToEdge;
  final across = (points[1] - points[0]) / distance;
  final down = (points[3] - points[0]) / distance;
  final topLeft = points[0] - (across + down) * _finderToEdge;
  final right = across * result.size.toDouble();
  final bottom = down * result.size.toDouble();
  return [topLeft, topLeft + right, topLeft + right + bottom, topLeft + bottom];
}

List<Offset> _boundsCorners(QrBounds bounds) => [
  Offset(bounds.minX, bounds.minY),
  Offset(bounds.maxX, bounds.minY),
  Offset(bounds.maxX, bounds.maxY),
  Offset(bounds.minX, bounds.maxY),
];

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
