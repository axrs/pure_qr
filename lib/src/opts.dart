import 'package:pure_qr/src/encode_qr.dart';
import 'package:pure_qr/src/info.dart';

/// Options controlling QR code generation in [encodeQR].
class QrOpts {
  /// Creates a set of QR code generation options.
  const QrOpts({
    this.ecc = ErrorCorrection.medium,
    this.encoding,
    this.version,
    this.mask,
    this.border = 2,
    this.scale,
  });

  /// Error correction level. Defaults to [ErrorCorrection.medium].
  final ErrorCorrection ecc;

  /// Payload encoding mode. When `null`, the smallest suitable mode is
  /// detected automatically via [QrInfo.detectType].
  final EncodingType? encoding;

  /// QR code version (1..40). When `null`, the smallest version that can
  /// hold the payload is selected automatically.
  final int? version;

  /// Mask pattern index (0..7). When `null`, the mask with the lowest
  /// penalty score is selected automatically.
  final int? mask;

  /// Quiet-zone border width in modules. Defaults to 2.
  final int border;

  /// Integer scale factor applied to the final bitmap. When `null` or 1,
  /// each module maps to a single pixel.
  final int? scale;
}
