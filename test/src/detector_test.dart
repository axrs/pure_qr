import 'package:pure_qr/pure_qr.dart' show QrOpts;
import 'package:pure_qr/src/alignment.dart';
import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/detector.dart';
import 'package:pure_qr/src/finder.dart';
import 'package:pure_qr/src/format_info.dart';
import 'package:pure_qr/src/image_point.dart';
import 'package:pure_qr/src/module_size.dart';
import 'package:pure_qr/src/pattern.dart';
import 'package:pure_qr/src/perspective.dart';
import 'package:test/test.dart';

import 'test_utils.dart';

/// Returns a bitmap of 200 x 200 pixels with a finder pattern at each of the [corners].
Bitmap _bitmapWithFinders(List<BitmapPoint> corners, {bool isNegative = false}) {
  final bitmap = blankBitmap(200, isNegative: isNegative);
  for (final corner in corners) {
    drawFinder(bitmap, corner, isNegative: isNegative);
  }
  return bitmap;
}

/// Matches a pattern whose center is less than 1 pixel away from ([x], [y]).
Matcher _isNear(double x, double y) => isA<Pattern>()
    .having((pattern) => pattern.x, 'x', closeTo(x, 1))
    .having((pattern) => pattern.y, 'y', closeTo(y, 1));

/// Draws a finder pattern with the center ([x], [y]) and modules of 2 pixels.
void _drawLargeFinder(Bitmap bitmap, {required int x, required int y}) {
  for (var dy = -7; dy < 7; dy++) {
    for (var dx = -7; dx < 7; dx++) {
      final ring = [dx ~/ 2, dy ~/ 2].map((each) => each.abs()).reduce((a, b) => a > b ? a : b);
      bitmap.set(x: x + dx, y: y + dy, v: ring != 2);
    }
  }
}

Pattern _at(double x, double y) => Pattern(x: x, y: y, moduleSize: 2);

void main() {
  test('detect gives the centers of the finder patterns, and an estimate of the fourth corner', () {
    final bitmap = _bitmapWithFinders([(x: 10, y: 10), (x: 80, y: 10), (x: 10, y: 80)]);

    final points = Detector.detect(bitmap)!.points;

    expect(points, hasLength(4));
    expect([
      points[0],
      points[1],
      points[3],
    ], containsAllInOrder([_isNear(13.5, 13.5), _isNear(83.5, 13.5), _isNear(13.5, 83.5)]));
  });

  test('detect finds the top left corner of a code that is upside down', () {
    final bitmap = _bitmapWithFinders([(x: 10, y: 80), (x: 80, y: 10), (x: 80, y: 80)]);

    final points = Detector.detect(bitmap)!.points;

    expect([
      points[0],
      points[1],
      points[3],
    ], containsAllInOrder([_isNear(83.5, 83.5), _isNear(13.5, 83.5), _isNear(83.5, 13.5)]));
  });

  test('detect finds light finder patterns on a dark background', () {
    final bitmap = _bitmapWithFinders([(x: 10, y: 10), (x: 80, y: 10), (x: 10, y: 80)], isNegative: true);

    expect(Detector.detect(bitmap)!.points.first, _isNear(13.5, 13.5));
  });

  test('detect gives no code if there is no finder pattern', () {
    expect(Detector.detect(blankBitmap(100)), isNull);
  });

  test('findFinder ignores a finder pattern with a light center', () {
    final bitmap = _bitmapWithFinders([(x: 10, y: 10), (x: 180, y: 10), (x: 10, y: 180), (x: 100, y: 100)])
      ..set(x: 103, y: 103, v: false);

    final (topLeft, topRight, bottomLeft) = findFinder(bitmap)!;

    expect([
      topLeft,
      topRight,
      bottomLeft,
    ], containsAllInOrder([_isNear(13.5, 13.5), _isNear(183.5, 13.5), _isNear(13.5, 183.5)]));
  });

  test('findAlignment finds an alignment pattern near the estimate', () {
    final bitmap = blankBitmap(50)
      ..rectV(c: (x: 20, y: 20), size: (width: 5, height: 5), v: true)
      ..rectV(c: (x: 21, y: 21), size: (width: 3, height: 3), v: false)
      ..set(x: 22, y: 22, v: true);

    final found = findAlignment(
      bm: bitmap,
      est: const Pattern(x: 24, y: 21, moduleSize: 1),
      allowanceFactor: 10,
    );

    expect(found, _isNear(22.5, 22.5));
  });

  test('sampleCode with equal corners gives the same modules', () {
    final bitmap = blankBitmap(10)..set(x: 5, y: 3, v: true);
    const List<ImagePoint> corners = [(x: 0, y: 0), (x: 10, y: 0), (x: 10, y: 10), (x: 0, y: 10)];

    expect('${sampleCode(bitmap, size: 10, from: corners, to: corners)}', '$bitmap');
  });

  test('sampleCodeInfo reads the information of a code as sampleCode does, and no other module', () {
    final code = encodeCode(text: 'INFO', opts: const QrOpts(version: 7, border: 0));
    final size = code.width;
    final List<ImagePoint> corners = [
      (x: 0, y: 0),
      (x: size + 0.0, y: 0),
      (x: size + 0.0, y: size + 0.0),
      (x: 0, y: size + 0.0),
    ];

    final info = sampleCodeInfo(code, size: size, from: corners, to: corners);
    final full = sampleCode(code, size: size, from: corners, to: corners);

    expect(readCodeInfo(info), readCodeInfo(full));
    expect(readCodeInfo(info), isNotNull);
    expect(info.get(x: size ~/ 2, y: size ~/ 2), isFalse);
  });

  test('the run length is not a number if the line leaves the bitmap with no run', () {
    final blank = Bitmap(width: 40, height: 40);

    expect(measureFinder(blank, (x: 5.3, y: 5.6), (x: 30.1, y: 2.2)), isNaN);
  });

  test('the search for an alignment pattern stays in the bitmap at the top edge', () {
    final blank = Bitmap(width: 40, height: 40);

    expect(findAlignment(bm: blank, est: _at(20, 5), allowanceFactor: 4), isNull);
  });

  test('a trio with no module size that the detector can measure gives no code', () {
    final blank = Bitmap(width: 40, height: 40);

    expect(Detector.detectTrio(bm: blank, trio: (_at(8, 8), _at(30, 8), _at(8, 30))), isNull);
  });

  test('a trio that is too large for a QR code gives no code', () {
    final bitmap = Bitmap(width: 500, height: 500);
    const centers = [(20, 20), (480, 20), (20, 480)];
    for (final (x, y) in centers) {
      _drawLargeFinder(bitmap, x: x, y: y);
    }

    expect(Detector.detectTrio(bm: bitmap, trio: (_at(20, 20), _at(480, 20), _at(20, 480))), isNull);
  });
}
