import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_codes/pure_codes.dart';
import 'package:pure_codes/src/core/brightness.dart';
import 'package:test/test.dart';

const _width = 13;
const _height = 5;

/// Returns random pixels with [padding] bytes after each row. The first pixel is at the position [offset] of the buffer.
CodeImage _imageOf(ImageFormat format, {required int stride, required int padding, int offset = 0}) {
  final bytesPerRow = _width * stride + padding;
  final random = math.Random(3);
  final bytes = Uint8List.fromList([for (var i = 0; i < offset + bytesPerRow * _height; i++) random.nextInt(256)]);
  return CodeImage(
    width: _width,
    height: _height,
    data: .sublistView(bytes, offset),
    format: format,
    bytesPerRow: bytesPerRow,
    pixelStride: stride,
  );
}

List<int> _expectedOf(CodeImage image) => [
  for (var y = 0; y < image.height; y++)
    for (var x = 0; x < image.width; x++) _brightnessAt(image, y * image.bytesPerRow + x * image.pixelStride),
];

int _brightnessAt(CodeImage image, int i) =>
    image.format == .grayscale ? image.data[i] : (image.data[i] + 2 * image.data[i + 1] + image.data[i + 2]) >> 2;

void main() {
  for (final (format, stride) in [
    (ImageFormat.grayscale, 1),
    (ImageFormat.grayscale, 2),
    (ImageFormat.rgb, 3),
    (ImageFormat.rgba, 4),
  ]) {
    for (final padding in [0, 3, 8]) {
      for (final offset in [0, 1]) {
        test('reads ${format.name}, stride $stride, padding $padding, offset $offset', () {
          final image = _imageOf(format, stride: stride, padding: padding, offset: offset);
          final out = Uint8List(_width * _height);
          writeBrightness(image, out: out);
          expect(out, _expectedOf(image));
        });
      }
    }
  }
}
