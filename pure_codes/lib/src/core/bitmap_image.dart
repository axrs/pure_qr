import 'dart:typed_data';

import 'package:pure_codes/src/core/bitmap.dart';
import 'package:pure_codes/src/core/image.dart';

/// Returns [bitmap] as a grayscale image, with one pixel for each pixel of the bitmap.
CodeImage imageOfBitmap(Bitmap bitmap) {
  final Bitmap(:width, :height) = bitmap;
  final data = Uint8List(width * height);
  for (var i = 0; i < data.length; i++) {
    data[i] = bitmap.get(x: i % width, y: i ~/ width) ? 0 : 0xFF;
  }
  return CodeImage(width: width, height: height, data: data, format: .grayscale);
}
