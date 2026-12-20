import 'dart:typed_data';

import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/detector.dart';
import 'package:pure_qr/src/image.dart';
import 'package:pure_qr/src/image_point.dart';
import 'package:pure_qr/src/perspective.dart';

/// The number of values in the shape of a grid.
const kShapeLength = 16;

/// The color of a position that is not in the image.
const kNoColor = 2;

/// The distance from the center of a module to the other positions that the sampler reads, in modules.
const _sampleOffset = 0.2;

/// The positions in a module that give its color.
const _colorOffsets = [(x: 0, y: 0), (x: -1, y: 0), (x: 1, y: 0), (x: 0, y: -1), (x: 0, y: 1)];

/// The first estimate of the position of a code.
///
/// The `points` are the centers of the top left, top right and bottom left finder patterns, and the corner that makes
/// the fourth point of a square: top left, top right, bottom right, bottom left.
typedef GridBase = ({int size, double moduleSize, List<ImagePoint> points});

/// The positions of the modules of a code on paper that is not flat.
///
/// The grid is a perspective transform, and a parabola for each direction. The parabola is zero at the finder patterns,
/// and its height is different on the two sides of the code. This is sufficient for a bottle or a bag.
final class BentGrid {
  /// Creates the grid of [base] with the changes of [shape], which are in modules.
  ///
  /// The shape has `x` and `y` for each of the four points. Then it has `x` and `y` of these bends: along the rows,
  /// along the columns, the change of the first bend from top to bottom, and the change of the second from left to right.
  factory BentGrid(GridBase base, Float64List shape) {
    final (:size, :moduleSize, :points) = base;
    final far = size - kFinderCenter;
    final transform = perspectiveOf(
      from: [
        for (final (i, point) in points.indexed)
          (x: point.x + shape[2 * i] * moduleSize, y: point.y + shape[2 * i + 1] * moduleSize),
      ],
      to: [
        (x: kFinderCenter, y: kFinderCenter),
        (x: far, y: kFinderCenter),
        (x: far, y: far),
        (x: kFinderCenter, y: far),
      ],
    );
    return BentGrid._(transform, shape, size: size, bendSize: 4 * moduleSize);
  }

  BentGrid._(Perspective transform, this._shape, {required this._size, required this._bendSize})
    : _a = transform[0][0],
      _b = transform[0][1],
      _c = transform[0][2],
      _d = transform[1][0],
      _e = transform[1][1],
      _f = transform[1][2],
      _g = transform[2][0],
      _h = transform[2][1],
      _i = transform[2][2];

  final int _size;

  /// The factor that makes the height of a parabola one module.
  final double _bendSize;
  final Float64List _shape;

  // The perspective transform. Separate fields are faster than lists.
  final double _a;
  final double _b;
  final double _c;
  final double _d;
  final double _e;
  final double _f;
  final double _g;
  final double _h;
  final double _i;

  /// Returns the position in the image of the position ([u], [v]) of the code.
  @pragma('vm:prefer-inline')
  ImagePoint positionOf(double u, double v) {
    final side = _size - 2 * kFinderCenter;
    final s = (u - kFinderCenter) / side;
    final t = (v - kFinderCenter) / side;
    final alongRow = s * (1 - s) * _bendSize;
    final alongColumn = t * (1 - t) * _bendSize;
    final divisor = _g * u + _h * v + _i;
    final x =
        (_a * u + _b * v + _c) / divisor +
        alongRow * (_shape[8] + _shape[12] * t) +
        alongColumn * (_shape[10] + _shape[14] * s);
    final y =
        (_d * u + _e * v + _f) / divisor +
        alongRow * (_shape[9] + _shape[13] * t) +
        alongColumn * (_shape[11] + _shape[15] * s);
    return (x: x, y: y);
  }

  /// Returns the color of the image at the position ([u], [v]) of the code: 1 is dark, 0 is light, or [kNoColor].
  @pragma('vm:prefer-inline')
  int colorAt(Bitmap bitmap, double u, double v) {
    final (:x, :y) = positionOf(u, v);
    // This is also false if the position is not a number.
    if (!(x >= 0 && y >= 0 && x < bitmap.width && y < bitmap.height)) return kNoColor;
    return bitmap.get(x: x.toInt(), y: y.toInt()) ? 1 : 0;
  }

  /// Reads the modules from [bitmap], and writes them to [out]. Most of five positions in a module give its color.
  Bitmap sample(Bitmap bitmap, {Bitmap? out}) {
    final code = (out ?? Bitmap(width: _size, height: _size))..reset(width: _size, height: _size);
    for (var y = 0; y < _size; y++) {
      for (var x = 0; x < _size; x++) {
        code.set(x: x, y: y, v: _isDark(bitmap, x + 0.5, y + 0.5));
      }
    }
    return code;
  }

  /// Returns the average brightness of the center of each module of [image], which is grayscale with no padding.
  ///
  /// One pixel of the grid is [scale] pixels of the image. The result also has one line of modules on each side of the
  /// code.
  Float64List brightnessOf(QrImage image, {required double scale}) {
    final side = _size + 2;
    final values = Float64List(side * side);
    for (var y = 0; y < side; y++) {
      for (var x = 0; x < side; x++) {
        values[y * side + x] = _averageOf(image, x - 0.5, y - 0.5, scale: scale);
      }
    }
    return values;
  }

  double _averageOf(QrImage image, double u, double v, {required double scale}) {
    var sum = 0.0;
    for (var y = -1; y <= 1; y++) {
      for (var x = -1; x <= 1; x++) {
        final position = positionOf(u + x * _sampleOffset, v + y * _sampleOffset);
        sum += _brightnessAt(image, (x: position.x * scale, y: position.y * scale));
      }
    }
    return sum / 9;
  }

  bool _isDark(Bitmap bitmap, double u, double v) {
    var dark = 0;
    for (final offset in _colorOffsets) {
      if (colorAt(bitmap, u + offset.x * _sampleOffset, v + offset.y * _sampleOffset) == 1) dark++;
    }
    return dark > _colorOffsets.length ~/ 2;
  }
}

/// Returns the brightness between the centers of the 4 pixels around [position]. Outside the image, returns the
/// brightness of the nearest position.
double _brightnessAt(QrImage image, ImagePoint position) {
  final QrImage(:data, :width) = image;
  final x = _limit(position.x - 0.5, width);
  final y = _limit(position.y - 0.5, image.height);
  final (column, row) = (x.toInt(), y.toInt());
  final (right, down) = (x - column, y - row);
  final i = row * width + column;
  final above = data[i] * (1 - right) + data[i + 1] * right;
  final below = data[i + width] * (1 - right) + data[i + width + 1] * right;
  return above * (1 - down) + below * down;
}

/// Returns the nearest position that has a pixel before it and a pixel after it.
double _limit(double position, int size) {
  // This is also false if the position is not a number.
  if (!(position >= 0)) return 0;
  return position < size - 1 ? position : size - 1 - 1e-3;
}
