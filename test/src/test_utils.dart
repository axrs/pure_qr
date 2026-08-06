import 'dart:io';
import 'dart:typed_data';

import 'package:dart_pmqr/dart_pmqr.dart';
import 'package:image/image.dart' as img;

QrImage readJPEG(String path) {
  final bytes = File(path).readAsBytesSync();
  final image = img.decodeJpg(bytes);
  if (image == null) throw Exception('Failed to decode JPEG: $path');

  // Convert to RGBA bytes as expected by our decoder if we were following the JS version.
  // lib/src/decoder.dart seems to support multiple formats.

  final img.Image rgbaImage;
  if (image.numChannels == 4) {
    rgbaImage = image;
  } else {
    rgbaImage = image.convert(format: img.Format.uint8, numChannels: 4);
  }
  final rgbaBytes = rgbaImage.toUint8List();

  return QrImage(
    width: rgbaImage.width,
    height: rgbaImage.height,
    data: rgbaBytes,
    format: .rgba,
  );
}

QrImage readPNG(String path) {
  final bytes = File(path).readAsBytesSync();
  final image = img.decodePng(bytes);
  if (image == null) throw Exception('Failed to decode PNG: $path');

  // Convert to RGBA bytes as expected by our decoder if we were following the JS version.
  // lib/src/decoder.dart seems to support multiple formats.

  final img.Image rgbaImage;
  if (image.numChannels == 4) {
    rgbaImage = image;
  } else {
    rgbaImage = image.convert(format: img.Format.uint8, numChannels: 4);
  }
  final rgbaBytes = rgbaImage.toUint8List();

  return QrImage(
    width: rgbaImage.width,
    height: rgbaImage.height,
    data: rgbaBytes,
    format: .rgba,
  );
}
