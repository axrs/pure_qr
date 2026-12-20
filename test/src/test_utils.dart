import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:pure_qr/pure_qr.dart';

/// Reads the JPEG file at [path].
QrImage readJPEG(String path) => _toQrImage(img.decodeJpg(File(path).readAsBytesSync()), path);

/// Reads the PNG file at [path].
QrImage readPNG(String path) => _toQrImage(img.decodePng(File(path).readAsBytesSync()), path);

QrImage _toQrImage(img.Image? decoded, String path) {
  if (decoded == null) throw Exception('Failed to decode the image $path');
  final image = decoded.convert(format: img.Format.uint8, numChannels: 4);
  return QrImage(width: image.width, height: image.height, data: image.toUint8List(), format: .rgba);
}

/// Returns [bitmap] as the pixels of an image. A dark pixel is 0 and a light pixel is 255.
QrImage imageOfBitmap(Bitmap bitmap, {ImageFormat format = .grayscale}) {
  final stride = switch (format) {
    .grayscale => 1,
    .rgb => 3,
    .rgba => 4,
  };
  final data = Uint8List.fromList([
    for (var y = 0; y < bitmap.height; y++)
      for (var x = 0; x < bitmap.width; x++) ...List.filled(stride, bitmap.get(x: x, y: y) ? 0 : 255),
  ]);
  return QrImage(width: bitmap.width, height: bitmap.height, data: data, format: format);
}

/// Returns an image with a code of version 1 for each text, from left to right.
QrImage imageOfCodes(List<String> texts) {
  final codes = [for (final text in texts) encodeQR(text: text, opts: const QrOpts(version: 1, scale: 4, border: 4))];
  final side = codes.first.width;
  final row = Bitmap(width: side * codes.length, height: side);
  for (final (index, code) in codes.indexed) {
    row.embed(c: (x: index * side, y: 0), src: code);
  }
  return imageOfBitmap(row);
}
