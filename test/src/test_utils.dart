import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:pure_qr/pure_qr.dart';
import 'package:pure_qr/src/bitmap.dart';
import 'package:test/test.dart';

/// Returns the value of [result]. If [result] is a failure, the test fails.
T successOf<T>(QrResult<T> result) => switch (result) {
  QrSuccess(:final value) => value,
  final QrFailure<T> failure => fail('Expected a success, but got $failure'),
};

/// Returns the code of [text]. If `encodeQR` fails, the test fails.
Bitmap encodeCode({required String text, QrOpts? opts, int border = 2, int scale = 1}) =>
    successOf(encodeQR(text: text, opts: opts)).toBitmap(border: border, scale: scale);

/// Returns the bitmap of [text], as `Bitmap.parse` reads it. If the text is not valid, the test fails.
Bitmap parseBitmap(String text) => successOf(Bitmap.parse(text));

/// Returns a bitmap with the values of [rows]. Each row must have the same length.
Bitmap bitmapOf(List<List<bool?>> rows) {
  final bitmap = Bitmap(width: rows.first.length, height: rows.length);
  for (final (y, row) in rows.indexed) {
    for (final (x, value) in row.indexed) {
      bitmap.set(x: x, y: y, v: value);
    }
  }
  return bitmap;
}

/// Returns the codes that `QrDecoder.decode` reads in [image]. If the decode fails, the test fails.
List<QrDecodeResult> decodeAll(
  QrImage image, {
  QrDecoderState? state,
  QrDecodeOptions options = const QrDecodeOptions(),
}) => successOf(QrDecoder.decode(image, state: state, options: options));

/// Returns the first code that `QrDecoder.decode` reads in [image], with `stopAtFirst`. If there is no code, the test
/// fails.
QrDecodeResult decodeFirst(
  QrImage image, {
  QrDecoderState? state,
  QrDecodeOptions options = const QrDecodeOptions(),
}) {
  final first = QrDecodeOptions(resultImage: options.resultImage, uniqueOnly: options.uniqueOnly, stopAtFirst: true);
  final results = decodeAll(image, state: state, options: first);
  return results.isEmpty ? fail('The image has no code that the decoder can read') : results.first;
}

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
  final codes = [for (final text in texts) encodeCode(text: text, opts: const QrOpts(version: 1), scale: 4, border: 4)];
  final side = codes.first.width;
  final row = Bitmap(width: side * codes.length, height: side);
  for (final (index, code) in codes.indexed) {
    row.embed(c: (x: index * side, y: 0), src: code);
  }
  return imageOfBitmap(row);
}

/// Returns a gray image. The function [brightnessAt] gives the brightness of a pixel, from 0 to 255.
QrImage imageOf(
  int Function(int x, int y) brightnessAt, {
  required int width,
  required int height,
  ImageFormat format = .grayscale,
}) {
  List<int> pixel(int value) => switch (format) {
    .grayscale => [value],
    .rgb => [value, value, value],
    .rgba => [value, value, value, 255],
  };
  final data = Uint8List.fromList([
    for (var y = 0; y < height; y++)
      for (var x = 0; x < width; x++) ...pixel(brightnessAt(x, y)),
  ]);
  return QrImage(width: width, height: height, data: data, format: format);
}

/// Returns a bitmap in which each pixel is light. If [isNegative] is `true`, each pixel is dark.
Bitmap blankBitmap(int side, {bool isNegative = false}) =>
    Bitmap(width: side, height: side)..rectV(c: (x: 0, y: 0), size: (width: side, height: side), v: isNegative);

/// Draws a finder pattern with modules of 1 pixel. Its top left corner is [corner].
void drawFinder(Bitmap bitmap, BitmapPoint corner, {bool isNegative = false}) {
  final (:x, :y) = corner;
  bitmap
    ..rectV(c: corner, size: (width: 7, height: 7), v: !isNegative)
    ..rectV(c: (x: x + 1, y: y + 1), size: (width: 5, height: 5), v: isNegative)
    ..rectV(c: (x: x + 2, y: y + 2), size: (width: 3, height: 3), v: !isNegative);
}
