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

  /// Returns a description of the first value that is not valid, or `null` if all the values are valid.
  ///
  /// The [version] must be from 1 to 40, and the [mask] from 0 to 7. The package cannot encode [EncodingType.kanji] and
  /// [EncodingType.eci].
  String? get problem {
    if (version case final value? when value < 1 || value > 40) return 'version is $value, but it must be 1 to 40';
    if (mask case final value? when value < 0 || value > 7) return 'mask is $value, but it must be 0 to 7';
    if (encoding case final value? when value == .kanji || value == .eci) {
      return 'pure_qr cannot encode the encoding ${value.name}';
    }
    return null;
  }
}
