import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pure_qr/pure_qr.dart' hide Point, Size;
import 'package:pure_qr_example/src/result_image.dart';

QrResultImage imageOf(List<int> data, QrResultImageFormat format, {int width = 2, int stride = 1, int? bytesPerRow}) =>
    QrResultImage(
      width: width,
      height: 1,
      data: Uint8List.fromList(data),
      format: format,
      mode: QrResultImageMode.modules,
      sourceRect: const QrRect(left: 0, top: 0, width: 2, height: 1),
      bytesPerRow: bytesPerRow ?? width * stride,
      pixelStride: stride,
    );

void main() {
  test('a grayscale pixel becomes three equal channels', () {
    expect(rgbaOf(imageOf([10, 200], QrResultImageFormat.grayscale)), [10, 10, 10, 255, 200, 200, 200, 255]);
  });

  test('a binary pixel of 1 is black', () {
    expect(rgbaOf(imageOf([1, 0], QrResultImageFormat.binary)), [0, 0, 0, 255, 255, 255, 255, 255]);
  });

  test('an RGBA pixel keeps its colors and becomes opaque', () {
    expect(rgbaOf(imageOf([1, 2, 3, 0, 4, 5, 6, 9], QrResultImageFormat.rgba, stride: 4)), [
      1,
      2,
      3,
      255,
      4,
      5,
      6,
      255,
    ]);
  });
}
