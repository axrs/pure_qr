import 'package:pure_qr/src/tone.dart';
import 'package:test/test.dart';

import 'test_utils.dart';

void main() {
  test('the differences between dark pixels become larger', () {
    final bright = brightenShadows(imageOf((x, y) => const [0, 8, 16, 128, 255][x], width: 5, height: 1));

    expect(bright.data, [0, 51, 80, 207, 255]);
  });
}
