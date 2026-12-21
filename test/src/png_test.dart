import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:pure_qr/pure_qr.dart';
import 'package:test/test.dart';

import 'test_utils.dart';

/// Returns an image of [width] x [height] pixels with a pattern, and [padding] bytes after each row.
QrImage _patternImage({required int width, required int height, required ImageFormat format, int padding = 0}) {
  final channels = switch (format) {
    .grayscale => 1,
    .rgb => 3,
    .rgba => 4,
  };
  final bytesPerRow = width * channels + padding;
  final data = Uint8List(bytesPerRow * height);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width * channels; x++) {
      // Long runs, short runs and changes, so that the file has matches and literal bytes.
      data[y * bytesPerRow + x] = x < width ? 255 : (x * 7 + y * 13) % 256;
    }
  }
  return QrImage(width: width, height: height, data: data, format: format, bytesPerRow: bytesPerRow);
}

/// Returns the channels of each pixel of [image], with no padding.
List<int> _pixelsOf(QrImage image) => [
  for (var y = 0; y < image.height; y++)
    for (var x = 0; x < image.width * image.bytesPerPixel; x++) image.data[y * image.bytesPerRow + x],
];

void main() {
  for (final format in ImageFormat.values) {
    test('a $format image has the same pixels after it is read again', () {
      final image = _patternImage(width: 300, height: 7, format: format, padding: 5);
      final decoded = img.decodePng(successOf(QrPng.encode(image)))!;

      expect((decoded.width, decoded.height, decoded.numChannels), (300, 7, image.bytesPerPixel));
      expect(decoded.toUint8List(), _pixelsOf(image));
    });
  }

  test('the file starts with the PNG signature', () {
    final png = successOf(QrPng.encode(_patternImage(width: 1, height: 1, format: .grayscale)));

    expect(png.take(8), [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
  });

  test('render gives the pixels of QrRaster, and is much smaller than the pixels', () {
    final symbol = successOf(encodeQR(text: 'https://example.com/png'));
    const style = QrStyle(modules: QrModuleStyle(shape: .dot));
    final png = successOf(QrPng.render(symbol, style: style, size: 400));
    final raster = successOf(QrRaster.render(symbol, style: style, size: 400));

    expect(img.decodePng(png)!.toUint8List(), raster.data);
    expect(png.length, lessThan(raster.data.length ~/ 10));
  });

  test('an image with too little data, or a style that is not valid, is a failure', () {
    final short = QrImage(width: 10, height: 10, data: Uint8List(99), format: .grayscale);
    final symbol = successOf(encodeQR(text: 'x'));

    expect(
      QrPng.encode(short),
      isA<QrFailure<Uint8List>>().having((f) => f.reason, 'reason', QrFailureReason.invalidImage),
    );
    expect(QrPng.render(symbol, size: 0), isA<QrFailure<Uint8List>>());
  });
}
