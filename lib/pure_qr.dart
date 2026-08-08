/// Pure Dart port of Paul Miller's QR code generator & reader.
library;

import 'dart:typed_data';

import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/encoder.dart';
import 'package:pure_qr/src/info.dart';
import 'package:pure_qr/src/painter.dart';

export 'src/bitmap.dart';
export 'src/debug.dart' show qrDebugEnabled, qrLog, qrLogVerbose;
export 'src/decoder.dart'
    show
        ImageFormat,
        Pattern,
        QrBounds,
        QrDecodeResult,
        QrDecoder,
        QrImage,
        QrDecoderState,
        QrRect,
        QrResultImageMode,
        QrResultImageFormat,
        QrResultImageOptions,
        QrDecodeOptions,
        QrResultImage;
export 'src/encoder.dart';
export 'src/gf.dart';
export 'src/info.dart';
export 'src/painter.dart';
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

  var version = options.version;
  Uint8List? data;

  if (version != null) {
    data = encodeBytes(version: version, ecc: options.ecc, data: text, type: encoding);
  } else {
    for (var i = 1; i <= 40; i++) {
      try {
        data = encodeBytes(version: i, ecc: options.ecc, data: text, type: encoding);
        version = i;
        break;
      } catch (e) {
        if (i == 40) rethrow;
      }
    }
  }

  if (version == null || data == null) {
    throw Exception('Failed to encode QR code');
  }

  var res = drawQRBest(version: version, ecc: options.ecc, data: data, maskIdx: options.mask);

  if (options.border > 0) {
    res = res.border(size: options.border, v: false);
  }

  if (options.scale != null && options.scale! > 1) {
    res = res.scale(factor: options.scale!);
  }

  return res;
}
