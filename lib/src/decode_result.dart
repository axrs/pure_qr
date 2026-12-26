import 'package:pure_qr/src/bounds.dart';
import 'package:pure_qr/src/info.dart';
import 'package:pure_qr/src/pattern.dart';
import 'package:pure_qr/src/result_image.dart';

/// The distance from the center of a finder pattern to the edge of the code, in modules.
const _finderToEdge = 3.5;

/// A decoded QR code: its payload plus location and code parameters.
class QrDecodeResult {
  /// Creates a decode result.
  const QrDecodeResult({
    required this.text,
    required this.bounds,
    required this.points,
    required this.version,
    required this.size,
    required this.ecc,
    required this.mask,
    required this.moduleSize,
    this.resultImage,
  });

  /// Decoded payload.
  final String text;

  /// Bounding box of the code within the source image, in pixels.
  final QrBounds bounds;

  /// Detected pattern centers in image coordinates:
  /// top-left, top-right, bottom-right, bottom-left.
  final List<Pattern> points;

  /// The corners of the code in the image: top left, top right, bottom right and bottom left of the upright code.
  ///
  /// The corners come from the centers of the three finder patterns. If the camera has a large angle to the code, the
  /// bottom right corner is not exact. A result with fewer than four [points] gives the corners of [bounds].
  List<({double x, double y})> get corners {
    if (points.length < 4) {
      final QrBounds(:minX, :minY, :maxX, :maxY) = bounds;
      return [(x: minX, y: minY), (x: maxX, y: minY), (x: maxX, y: maxY), (x: minX, y: maxY)];
    }
    final [topLeft, topRight, _, bottomLeft, ...] = points;
    final distance = size - 2 * _finderToEdge;
    ({double x, double y}) at(double across, double down) => (
      x: topLeft.x + ((topRight.x - topLeft.x) * across + (bottomLeft.x - topLeft.x) * down) / distance,
      y: topLeft.y + ((topRight.y - topLeft.y) * across + (bottomLeft.y - topLeft.y) * down) / distance,
    );
    const near = -_finderToEdge;
    final far = size - _finderToEdge;
    return [at(near, near), at(far, near), at(far, far), at(near, far)];
  }

  /// QR code version (1..40).
  final int version;

  /// Code size in modules per side.
  final int size;

  /// Error correction level.
  final ErrorCorrection ecc;

  /// Mask pattern index (0..7).
  final int mask;

  /// Estimated module size in pixels.
  final double moduleSize;

  /// Optional extracted image data.
  final QrResultImage? resultImage;

  @override
  String toString() =>
      'QrDecodeResult(text: $text, bounds: $bounds, version: $version, '
      'size: $size, ecc: ErrorCorrection.${ecc.name}, mask: $mask, moduleSize: $moduleSize, '
      'resultImage: ${resultImage != null ? 'present' : 'null'})';
}
