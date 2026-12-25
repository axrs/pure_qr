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

/// Returns [bitmap] as SVG text, on a light background. One unit of the drawing is one pixel of the bitmap.
String svgOfBitmap(Bitmap bitmap) {
  final Bitmap(:width, :height) = bitmap;
  final path = [
    for (var y = 0; y < height; y++)
      for (var x = 0; x < width; x++)
        if (bitmap.get(x: x, y: y)) 'M$x ${y}h1v1h-1z',
  ].join();
  return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 $width $height" shape-rendering="crispEdges">'
      '<path fill="#fff" d="M0 0h${width}v${height}H0z"/><path d="$path"/></svg>';
}
