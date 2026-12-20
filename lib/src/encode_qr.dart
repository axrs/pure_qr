import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/encoder.dart';
import 'package:pure_qr/src/info.dart';
import 'package:pure_qr/src/opts.dart';
import 'package:pure_qr/src/painter.dart';
import 'package:pure_qr/src/segment.dart';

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
