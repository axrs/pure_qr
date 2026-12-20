/// Pure Dart port of Paul Miller's QR code generator & reader.
library;

import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/encoder.dart';
import 'package:pure_qr/src/info.dart';
import 'package:pure_qr/src/painter.dart';
import 'package:pure_qr/src/segment.dart';

export 'src/bitmap.dart';
export 'src/bounds.dart';
export 'src/debug.dart' show qrDebugEnabled, qrLog, qrLogVerbose;
export 'src/decode_options.dart';
export 'src/decode_result.dart';
export 'src/decoder.dart';
export 'src/decoder_state.dart' show QrDecoderState;
export 'src/encoder.dart';
export 'src/gf.dart';
export 'src/image.dart';
export 'src/info.dart';
export 'src/painter.dart';
export 'src/pattern.dart' show Pattern;
export 'src/result_image.dart';
export 'src/rs.dart';
export 'src/worker.dart';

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

/// Encodes [text] into a QR code [Bitmap].
///
/// Generation is controlled by [opts]; when omitted, sensible defaults are
/// used (medium error correction, auto-detected encoding, smallest fitting
/// version, best mask, and a 2-module border).
///
/// Throws an [Exception] if the payload does not fit in any QR version.
Bitmap encodeQR({
  required String text,
  QrOpts? opts,
}) {
  final options = opts ?? const QrOpts();
  final encoding = options.encoding ?? QrInfo.detectType(text);

  final version = options.version ?? _smallestVersion(options.ecc, encoding, text);
  final data = encodeBytes(version: version, ecc: options.ecc, data: text, type: encoding);

  final code = drawQRBest(version: version, ecc: options.ecc, data: data, maskIdx: options.mask);
  return _applyLayout(options, code);
}

/// Adds the border, and then makes each module larger.
Bitmap _applyLayout(QrOpts options, Bitmap code) {
  final framed = options.border > 0 ? code.border(size: options.border, v: false) : code;
  return switch (options.scale) {
    final factor? when factor > 1 => framed.scale(factor: factor),
    _ => framed,
  };
}

/// Returns the smallest version that can hold [text], or 40 if no version can hold it.
int _smallestVersion(ErrorCorrection ecc, EncodingType encoding, String text) {
  final segment = Segment.encode(text, type: encoding, encoder: utf8ToBytes);
  for (var version = 1; version < 40; version++) {
    if (segment.fits(version: version, ecc: ecc)) return version;
  }
  return 40;
}
