/// Pure Dart port of Paul Miller's QR code generator & reader.
library;

import 'dart:typed_data';

import 'package:dart_pmqr/src/bitmap.dart';
import 'package:dart_pmqr/src/encoder.dart';
import 'package:dart_pmqr/src/info.dart';
import 'package:dart_pmqr/src/painter.dart';

export 'src/bitmap.dart';
export 'src/debug.dart' show qrDebugEnabled, qrLog, qrLogVerbose;
export 'src/decoder.dart' show ImageFormat, Pattern, QrBounds, QrDecodeResult, QrDecoder, QrImage;
export 'src/encoder.dart';
export 'src/gf.dart';
export 'src/info.dart';
export 'src/painter.dart';

/// QR Code generation options.
class QrOpts {
  const QrOpts({
    this.ecc = ErrorCorrection.medium,
    this.encoding,
    this.version,
    this.mask,
    this.border = 2,
    this.scale,
  });
  final ErrorCorrection ecc;
  final EncodingType? encoding;
  final int? version;
  final int? mask;
  final int border;
  final int? scale;
}

/// Encodes text into a QR code Bitmap.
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
