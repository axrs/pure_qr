import 'dart:math' as math;

import 'package:dart_pmqr/src/bitmap.dart';
import 'package:dart_pmqr/src/decoder.dart';
import 'package:test/test.dart';

Bitmap _randomBitmap({required int width, required int height, required math.Random rng}) {
  final bm = Bitmap(width: width, height: height);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      bm.set(x: x, y: y, v: rng.nextBool());
    }
  }
  return bm;
}

Bitmap _naiveNegate(Bitmap bm) {
  final neg = Bitmap(width: bm.width, height: bm.height);
  for (var y = 0; y < bm.height; y++) {
    for (var x = 0; x < bm.width; x++) {
      neg.set(
        x: x,
        y: y,
        v: !bm.get(x: x, y: y),
      );
    }
  }
  return neg;
}

int _cap(int value, {required int min, required int max}) {
  if (value < min) return min;
  if (value > max) return max;
  return value;
}

Bitmap _naiveDespeckle(Bitmap bm) {
  final out = Bitmap(width: bm.width, height: bm.height);
  final maxX = bm.width - 1;
  final maxY = bm.height - 1;
  for (var y = 0; y < bm.height; y++) {
    for (var x = 0; x < bm.width; x++) {
      var black = 0;
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          final nx = _cap(x + dx, min: 0, max: maxX);
          final ny = _cap(y + dy, min: 0, max: maxY);
          if (bm.get(x: nx, y: ny)) black++;
        }
      }
      out.set(x: x, y: y, v: black >= 5);
    }
  }
  return out;
}

int _naiveRun({required Bitmap bm, required int x, required int y, required int xEnd, required bool v}) {
  var len = 0;
  for (var ix = x; ix < xEnd; ix++) {
    if (bm.get(x: ix, y: y) == v) {
      len++;
    } else {
      break;
    }
  }
  return len;
}

void main() {
  final sizes = [(1, 1), (31, 3), (32, 4), (33, 5), (64, 8), (100, 7), (97, 33)];
  final rng = math.Random(42);

  group('Bitmap.negated', () {
    for (final (w, h) in sizes) {
      test('matches naive negate for ${w}x$h', () {
        final bm = _randomBitmap(width: w, height: h, rng: rng);
        expect(bm.negated().toString(), _naiveNegate(bm).toString());
      });
    }

    test('undefined pixels become black (defined)', () {
      final bm = Bitmap(width: 40, height: 2);
      bm.set(x: 5, y: 0, v: true);
      final neg = bm.negated();
      expect(neg.isDefined(x: 0, y: 0), isTrue);
      expect(neg.get(x: 0, y: 0), isTrue);
      expect(neg.get(x: 5, y: 0), isFalse);
      expect(neg.get(x: 39, y: 1), isTrue);
    });
  });

  group('Detector.despeckle', () {
    for (final (w, h) in sizes) {
      test('matches naive 3x3 majority filter for ${w}x$h', () {
        final bm = _randomBitmap(width: w, height: h, rng: rng);
        expect(Detector.despeckle(bm).toString(), _naiveDespeckle(bm).toString());
      });
    }

    test('removes isolated pixel and keeps solid block', () {
      final bm = Bitmap(width: 40, height: 12);
      bm.set(x: 20, y: 2, v: true); // isolated speckle
      for (var y = 6; y < 11; y++) {
        for (var x = 6; x < 11; x++) {
          bm.set(x: x, y: y, v: true);
        }
      }
      final out = Detector.despeckle(bm);
      expect(out.get(x: 20, y: 2), isFalse);
      expect(out.get(x: 8, y: 8), isTrue);
    });
  });

  group('Bitmap.scanRun', () {
    for (final (w, h) in sizes) {
      test('matches naive run scanning for ${w}x$h', () {
        final bm = _randomBitmap(width: w, height: h, rng: rng);
        for (var y = 0; y < h; y++) {
          for (var x = 0; x < w; x++) {
            for (final v in [true, false]) {
              expect(
                bm.scanRun(x: x, y: y, xEnd: w, v: v),
                _naiveRun(bm: bm, x: x, y: y, xEnd: w, v: v),
                reason: 'x=$x y=$y v=$v',
              );
            }
          }
        }
      });
    }

    test('respects xEnd cap and empty range', () {
      final bm = Bitmap(width: 70, height: 1);
      for (var x = 0; x < 70; x++) {
        bm.set(x: x, y: 0, v: true);
      }
      expect(bm.scanRun(x: 0, y: 0, xEnd: 40, v: true), 40);
      expect(bm.scanRun(x: 10, y: 0, xEnd: 70, v: true), 60);
      expect(bm.scanRun(x: 50, y: 0, xEnd: 50, v: true), 0);
      expect(bm.scanRun(x: 0, y: 0, xEnd: 70, v: false), 0);
    });
  });
}
