import 'dart:typed_data';

import 'package:pure_qr/pure_qr.dart';
import 'package:pure_qr/src/tone.dart';
import 'package:test/test.dart';

import 'test_utils.dart';

void main() {
  test('the differences between dark pixels become larger', () {
    final bright = brightenShadows(imageOf((x, y) => const [0, 8, 16, 128, 255][x], width: 5, height: 1));

    expect(bright.data, [0, 51, 80, 207, 255]);
  });

  test('pixels that do not start at a multiple of 4 bytes give the same result', () {
    final aligned = imageOf((x, y) => (31 * x + 7 * y) % 256, width: 9, height: 5);
    final buffer = Uint8List(aligned.data.length + 1)..setAll(1, aligned.data);
    final image = QrImage(width: 9, height: 5, data: .sublistView(buffer, 1), format: .grayscale);

    expect(brightenShadows(image).data, brightenShadows(aligned).data);
  });
}
