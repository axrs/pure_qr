import 'package:pure_qr/src/bounds.dart';
import 'package:pure_qr/src/info.dart';
import 'package:pure_qr/src/pattern.dart';
import 'package:pure_qr/src/result_image.dart';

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
