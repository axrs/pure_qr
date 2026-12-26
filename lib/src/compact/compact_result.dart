import 'package:pure_qr/src/compact/compact_version.dart';
import 'package:pure_qr/src/info.dart';

/// A Micro QR code or rMQR code that a decoder read.
final class CompactQrResult {
  /// Creates a result.
  const CompactQrResult({
    required this.text,
    required this.format,
    required this.name,
    required this.width,
    required this.height,
    required this.ecc,
    required this.corners,
  });

  /// The text of the code.
  final String text;

  /// The kind of code.
  final CompactQrFormat format;

  /// The name of the size in the standard, for example `M3` or `R11x43`.
  final String name;

  /// The number of modules in a row.
  final int width;

  /// The number of rows.
  final int height;

  /// The error correction level, or `null` for the size `M1`.
  final ErrorCorrection? ecc;

  /// The corners in the image, in pixels: top left, top right, bottom right and bottom left of the upright code.
  final List<({double x, double y})> corners;

  @override
  String toString() => 'CompactQrResult($text, $name, ecc: ${ecc?.name})';
}
