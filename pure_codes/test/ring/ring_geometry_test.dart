import 'package:pure_codes/src/core/bitmap.dart';
import 'package:pure_codes/src/ring/curve_fit.dart';
import 'package:pure_codes/src/ring/gap_closer.dart';
import 'package:pure_codes/src/ring/quad.dart';
import 'package:pure_codes/src/ring/region.dart';
import 'package:test/test.dart';

/// Returns a bitmap of 80x80 pixels in which `isDark` selects the dark pixels.
Bitmap _draw(bool Function(int x, int y) isDark) =>
    Bitmap(width: 80, height: 80)
      ..rectFn(c: (x: 0, y: 0), size: (width: 80, height: 80), fn: (p, _) => isDark(p.x, p.y));

/// A dark ring with a width of 3 pixels, from (10, 10) to (70, 70).
bool _isRing(int x, int y) => x >= 10 && y >= 10 && x < 70 && y < 70 && !(x >= 13 && y >= 13 && x < 67 && y < 67);

List<Region> _darkRegions(Bitmap bitmap) =>
    findRegions(bitmap, minSide: 20, limit: 10).where((region) => region.isDark).toList();

void main() {
  test('findRegions returns the ring, and the area inside and outside it', () {
    final regions = findRegions(_draw(_isRing), minSide: 20, limit: 10);

    expect([for (final region in regions) (region.isDark, region.top)], [(false, 0), (true, 10), (false, 13)]);
  });

  test('findRegions connects dark pixels that touch at a corner', () {
    expect(_darkRegions(_draw((x, y) => x == y || x == y + 40)), hasLength(2));
  });

  test('quadOf returns the corners of the ring', () {
    final quad = quadOf(outlineOf(_darkRegions(_draw(_isRing)).single));

    expect(quad, unorderedEquals([(x: 10.0, y: 10.0), (x: 70.0, y: 10.0), (x: 70.0, y: 70.0), (x: 10.0, y: 70.0)]));
  });

  test('quadOf puts back a missing corner', () {
    final quad = quadOf(outlineOf(_darkRegions(_draw((x, y) => _isRing(x, y) && x + y > 35)).single));

    expect(quad?.any((corner) => (corner.x - 10).abs() < 1.5 && (corner.y - 10).abs() < 1.5), isTrue);
  });

  test('quadOf returns null for a triangle', () {
    expect(quadOf(outlineOf(_darkRegions(_draw((x, y) => x > y)).first)), isNull);
  });

  test('closeGaps connects the pieces of a ring', () {
    final cut = _draw((x, y) => _isRing(x, y) && (x + y - 80).abs() > 1);

    expect(_darkRegions(cut), hasLength(2));
    expect(_darkRegions(closeGaps(cut, isDark: true, distance: 2)), hasLength(1));
  });

  test('closeGaps makes light areas larger if the ring is light', () {
    final cut = _draw((x, y) => !_isRing(x, y) || (x + y - 80).abs() <= 1);
    final closed = closeGaps(cut, isDark: false, distance: 2);

    expect(findRegions(closed, minSide: 50, limit: 10).where((region) => !region.isDark), hasLength(1));
  });

  test('fitCurve ignores a third of the samples', () {
    final samples = [for (var i = 0; i < 30; i++) (x: i / 30, y: i % 3 == 0 ? 40.0 : 2 + 3 * i / 30)];

    final line = fitCurve(samples, degree: 1);

    expect(line?.first, closeTo(2, 0.05));
    expect(line?.last, closeTo(3, 0.05));
  });

  test('fitCurve returns null for too few samples', () {
    expect(fitCurve([(x: 0, y: 0), (x: 1, y: 1)], degree: 1), isNull);
  });
}
