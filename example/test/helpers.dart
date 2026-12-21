import 'dart:typed_data';

import 'package:pure_qr/pure_qr.dart';
import 'package:pure_qr_example/src/frame.dart';

/// Returns a frame with the code of [text], [scale] pixels for each module, and [padding] bytes at the end of each row.
LumaFrame frameWithCode(String text, {int scale = 4, int padding = 0}) {
  final code = encodeQR(text: text).valueOrNull!.toBitmap();
  final width = code.width * scale;
  final height = code.height * scale;
  final bytesPerRow = width + padding;
  final bytes = Uint8List(bytesPerRow * height)..fillRange(0, bytesPerRow * height, 255);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      if (code.get(x: x ~/ scale, y: y ~/ scale)) bytes[y * bytesPerRow + x] = 0;
    }
  }
  return (width: width, height: height, bytes: bytes, bytesPerRow: bytesPerRow);
}

/// Returns a frame of [width] x [height] light pixels.
LumaFrame emptyFrame({int width = 120, int height = 80}) => (
  width: width,
  height: height,
  bytes: Uint8List(width * height)..fillRange(0, width * height, 230),
  bytesPerRow: width,
);
