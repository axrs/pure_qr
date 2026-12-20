import 'package:pure_qr/src/alignment.dart';
import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/detector.dart';
import 'package:pure_qr/src/module_size.dart';
import 'package:pure_qr/src/pattern.dart';
import 'package:test/test.dart';

/// Draws a finder pattern with the center ([x], [y]) and modules of 2 pixels.
void _drawFinder(Bitmap bitmap, {required int x, required int y}) {
  for (var dy = -7; dy < 7; dy++) {
    for (var dx = -7; dx < 7; dx++) {
      final ring = [dx ~/ 2, dy ~/ 2].map((each) => each.abs()).reduce((a, b) => a > b ? a : b);
      bitmap.set(x: x + dx, y: y + dy, v: ring != 2);
    }
  }
}

Pattern _at(double x, double y) => Pattern(x: x, y: y, moduleSize: 2);

void main() {
  test('the run length is not a number if the line leaves the bitmap with no run', () {
    final blank = Bitmap(width: 40, height: 40);

    expect(measureFinder(blank, (x: 5.3, y: 5.6), (x: 30.1, y: 2.2)), isNaN);
  });

  test('the search for an alignment pattern stays in the bitmap at the top edge', () {
    final blank = Bitmap(width: 40, height: 40);

    expect(() => findAlignment(bm: blank, est: _at(20, 5), allowanceFactor: 4), throwsException);
  });

  test('a trio with no module size that the detector can measure throws an Exception', () {
    final blank = Bitmap(width: 40, height: 40);

    expect(() => Detector.detectTrio(bm: blank, trio: (_at(8, 8), _at(30, 8), _at(8, 30))), throwsException);
  });

  test('a trio that is too large for a QR code throws an Exception', () {
    final bitmap = Bitmap(width: 500, height: 500);
    const centers = [(20, 20), (480, 20), (20, 480)];
    for (final (x, y) in centers) {
      _drawFinder(bitmap, x: x, y: y);
    }

    expect(() => Detector.detectTrio(bm: bitmap, trio: (_at(20, 20), _at(480, 20), _at(20, 480))), throwsException);
  });
}
