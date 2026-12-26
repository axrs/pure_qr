import 'package:pure_codes/pure_codes.dart';
import 'package:pure_qr/pure_qr.dart' as qr;

/// Returns a QR code with its quiet zone, as a bitmap of this package.
Bitmap qrBitmapOf(String text, {ErrorCorrection ecc = .medium}) {
  final result = qr.encodeQR(
    text: text,
    opts: qr.QrOpts(ecc: qr.ErrorCorrection.values.byName(ecc.name)),
  );
  final code = switch (result) {
    qr.QrSuccess(:final value) => value.toBitmap(border: 4),
    qr.QrFailure(:final reason) => throw StateError('No code: $reason'),
  };
  return bitmapOf(code);
}

/// Returns [code] as a bitmap of this package.
Bitmap bitmapOf(qr.Bitmap code) => Bitmap(width: code.width, height: code.height)
  ..rectFn(
    c: (x: 0, y: 0),
    size: (width: code.width, height: code.height),
    fn: (p, _) => code.get(x: p.x, y: p.y),
  );

/// Returns a grayscale [image] as an image that `QrDecoder` can read.
qr.QrImage qrImageOf(CodeImage image) =>
    qr.QrImage(width: image.width, height: image.height, data: image.data, format: .grayscale);
