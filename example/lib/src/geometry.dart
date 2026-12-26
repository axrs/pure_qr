import 'dart:math' as math;
import 'dart:ui';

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
