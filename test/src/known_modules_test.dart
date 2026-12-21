import 'dart:math';

import 'package:pure_qr/pure_qr.dart';
import 'package:pure_qr/src/known_modules.dart';
import 'package:test/test.dart';

import 'test_utils.dart';

void main() {
  for (final version in [1, 2, 13]) {
    test('the known modules are the same as in a code of the version $version', () {
      final code = encodeCode(
        text: 'KNOWN',
        opts: QrOpts(version: version),
        border: 1,
      );
      final (:x, :y, :colors, weights: _, totalWeight: _) = knownModulesOf(code.width - 2);

      final drawn = [for (var i = 0; i < x.length; i++) code.get(x: x[i].floor() + 1, y: y[i].floor() + 1) ? 1 : 0];

      expect(drawn, colors);
    });
  }

  test('the centers of the finder patterns of a code all have the correct color', () {
    final code = encodeCode(text: 'CORES', opts: const QrOpts(version: 3), border: 0);

    expect(finderCoresOf(code.width).totalWeight, 3 * 25);
    expect(finderCoreShare(code), 1);
  });

  test('about half of the centers of the finder patterns of random modules have the correct color', () {
    final random = Random(3);
    final noise = bitmapOf([
      for (var y = 0; y < 29; y++) [for (var x = 0; x < 29; x++) random.nextBool()],
    ]);

    expect(finderCoreShare(noise), lessThan(kMinFinderCoreShare));
  });

  test('the total weight is the sum of the weights', () {
    final table = knownModulesOf(25);

    expect(table.weights.reduce((a, b) => a + b), table.totalWeight);
  });
}
