import 'dart:math' as math;

import 'package:pure_qr/pure_qr.dart';
import 'package:pure_qr/src/finder_check.dart';
import 'package:test/test.dart';

const _scale = 3;

Pattern _patternAt(double x, double y) => .new(x: x * _scale, y: y * _scale, moduleSize: _scale.toDouble());

void main() {
  final modules = encodeQR(text: 'hello').valueOrNull!.toBitmap(border: 0);
  final size = modules.width;
  final trio = (_patternAt(3.5, 3.5), _patternAt(size - 3.5, 3.5), _patternAt(3.5, size - 3.5));

  test('accepts the finder patterns of a code', () {
    expect(hasFinderCores(modules.scale(factor: _scale), trio, size: size), isTrue);
  });

  test('rejects noise', () {
    final random = math.Random(1);
    final noise = Bitmap(width: size * _scale, height: size * _scale);
    for (var y = 0; y < noise.height; y++) {
      for (var x = 0; x < noise.width; x++) {
        noise.set(x: x, y: y, v: random.nextBool());
      }
    }
    expect(hasFinderCores(noise, trio, size: size), isFalse);
  });

  test('rejects patterns outside the image', () {
    final far = (_patternAt(-90, -90), _patternAt(-60, -90), _patternAt(-90, -60));
    expect(hasFinderCores(modules, far, size: size), isFalse);
  });
}
