import 'dart:math' as math;

import 'package:pure_qr/pure_qr.dart';
import 'package:pure_qr/src/bent_grid.dart';
import 'package:pure_qr/src/grid_fitter.dart';
import 'package:pure_qr/src/image_point.dart';
import 'package:pure_qr/src/known_modules.dart';
import 'package:test/test.dart';

import 'test_utils.dart';

const _size = 25;
const _scale = 8;

/// The light area around the code, in pixels.
const _border = 64;

/// Returns the grid of a flat code, with the fourth point [error] modules too far to the right.
GridBase _baseWith({double error = 0}) {
  double at(double module) => _border + module * _scale;
  return (
    size: _size,
    moduleSize: _scale + 0.0,
    points: [
      (x: at(3.5), y: at(3.5)),
      (x: at(21.5), y: at(3.5)),
      (x: at(21.5 + error), y: at(21.5)),
      (x: at(3.5), y: at(21.5)),
    ],
  );
}

/// Returns an image of [code] in which the middle columns are [bend] modules too low. The finder patterns do not move.
Bitmap _imageOf(Bitmap code, {double bend = 0}) {
  const side = _size * _scale + 2 * _border;
  bool isDark(int x, int y) {
    final u = (x + 0.5 - _border) / _scale;
    final part = (u - 3.5) / (_size - 7);
    final v = (y + 0.5 - _border) / _scale - bend * 4 * part * (1 - part);
    return code.isInside(x: u.floor(), y: v.floor()) && code.get(x: u.floor(), y: v.floor());
  }

  return bitmapOf([
    for (var y = 0; y < side; y++) [for (var x = 0; x < side; x++) isDark(x, y)],
  ]);
}

void main() {
  final code = encodeCode(text: 'FITTER', opts: const QrOpts(version: 2), border: 0);

  test('all the known modules agree with the correct grid', () {
    expect(GridFitter(_imageOf(code), _baseWith()).share, 1);
  });

  test('the finder patterns agree with the grid also if the corner is wrong', () {
    expect(GridFitter(_imageOf(code), _baseWith(error: 3)).finderShare, 1);
  });

  test('few modules of the finder patterns agree with a grid in random pixels', () {
    final random = math.Random(5);
    const side = _size * _scale + 2 * _border;
    final noise = bitmapOf([
      for (var y = 0; y < side; y++) [for (var x = 0; x < side; x++) random.nextBool()],
    ]);

    expect(GridFitter(noise, _baseWith()).finderShare, lessThan(kMinFinderCoreShare));
  });

  test('placeCorner corrects a corner that is wrong by 3 modules', () {
    final fitter = GridFitter(_imageOf(code), _baseWith(error: 3))..placeCorner();

    expect(fitter.points[2].x, closeTo(_baseWith().points[2].x, _scale / 2));
    expect('${fitter.sample()}', '$code');
  });

  test('placePattern finds a finder pattern that is 2 modules from the guess', () {
    final (:size, :moduleSize, points: [topLeft, topRight, corner, bottomLeft]) = _baseWith();
    ImagePoint move(ImagePoint point) => (x: point.x - 2 * _scale, y: point.y + 2 * _scale);
    final points = [topLeft, move(topRight), move(corner), bottomLeft];
    final guess = (size: size, moduleSize: moduleSize, points: points);

    final fitter = GridFitter(_imageOf(code), guess)..placePattern(1);

    expect(fitter.points[1], topRight);
  });

  test('a fit of all the modules bends the grid', () {
    final fitter = GridFitter(_imageOf(code, bend: 1.5), _baseWith())
      ..fitKnown()
      ..fitAll();

    expect('${fitter.sample()}', '$code');
  });

  test('a grid that is not bent reads a bent code incorrectly', () {
    expect('${GridFitter(_imageOf(code, bend: 1.5), _baseWith()).sample()}', isNot('$code'));
  });

  test('a grid outside the image has light modules and no correct timing pattern', () {
    final fitter = GridFitter(blankBitmap(20), _baseWith())..placeCorner();

    expect(fitter.share, 0);
    expect(fitter.sample().popcnt(), 0);
  });
}
