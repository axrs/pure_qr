import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import '../frame.dart';
import 'lens.dart';
import 'space.dart';

/// The approximate number of pixels on the long side of a small picture.
const _longSide = 160;

/// Half of the width of a patch, and the distance between its samples, in pixels of the small picture.
const _reach = 10;
const _stride = 2;

/// The largest movement of a patch between two frames, in pixels of the small picture.
const _search = 9;

/// A patch with a smaller contrast cannot show the movement.
const _minContrast = 3.0;

/// The number of patches that must agree.
const _minPatches = 4;

/// A small copy of a camera frame, to see how the camera moved.
class SmallPicture {
  /// Creates the copy of [frame].
  factory SmallPicture.of(LumaFrame frame) {
    final step = math.max(1, (math.max(frame.width, frame.height) / _longSide).round());
    final (width, height) = (frame.width ~/ step, frame.height ~/ step);
    final pixels = Uint8List(width * height);
    // Each second pixel is sufficient, and the first one puts the samples around the center.
    final first = step.isEven
        ? 0
        : (step ~/ 2).isEven
        ? 0
        : 1;
    final side = (step - first + 1) ~/ 2;
    final samples = side * side;
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        var sum = 0;
        for (var dy = first; dy < step; dy += 2) {
          final row = (y * step + dy) * frame.bytesPerRow + x * step;
          for (var dx = first; dx < step; dx += 2) {
            sum += frame.bytes[row + dx];
          }
        }
        pixels[y * width + x] = sum ~/ samples;
      }
    }
    return SmallPicture._(width, height, step, pixels);
  }

  const SmallPicture._(this.width, this.height, this.step, this.pixels);

  /// The width in pixels.
  final int width;

  /// The height in pixels.
  final int height;

  /// The number of pixels of the frame for one pixel.
  final int step;

  /// The brightness of each pixel.
  final Uint8List pixels;

  /// The position of a pixel in the frame.
  Offset inFrame(double x, double y) => Offset((x + 0.5) * step, (y + 0.5) * step);
}

/// Returns the movement of the camera between two frames, in the frame of the camera at the second picture.
///
/// [turn] is the turn of the camera between the frames, from the sensor. The function removes its effect, and the rest of
/// the change is the movement. [distance] is the distance to the scene. Returns `null` if the pictures do not show it, for
/// example on a white wall or with too much blur.
Vec? movementBetween(
  SmallPicture before,
  SmallPicture after, {
  required Turn turn,
  required Lens lens,
  required double distance,
}) {
  if (before.width != after.width || before.height != after.height) return null;
  final shifts = [
    for (var row = 1; row <= 3; row++)
      for (var column = 1; column <= 5; column++)
        ?_shiftOf(before, after, turn: turn, lens: lens, at: (before.width * column ~/ 6, before.height * row ~/ 4)),
  ];
  if (shifts.length < _minPatches) return null;
  final (x, y) = (_median([for (final shift in shifts) shift.x]), _median([for (final shift in shifts) shift.y]));
  final limit = lens.pixel * before.step * 1.5;
  final good = [
    for (final shift in shifts)
      if ((shift.x - x).abs() < limit && (shift.y - y).abs() < limit) shift,
  ];
  if (good.length < math.max(_minPatches, shifts.length ~/ 2)) return null;
  // For a movement (a, b, c) of the camera, a point at (px, py) moves by (-a + c * px, -b + c * py) / distance.
  final system = LeastSquares(3)..add(const [0, 0, 1], 0, weight: 0.1);
  for (final shift in good) {
    system
      ..add([-1, 0, shift.at.x], shift.x * distance)
      ..add([0, -1, shift.at.y], shift.y * distance);
  }
  final movement = system.solve();
  return movement == null ? null : Vec(movement[0], movement[1], movement[2]);
}

/// Returns the change of the direction of the patch at [at] that the [turn] does not explain, or `null`.
({Vec at, double x, double y})? _shiftOf(
  SmallPicture before,
  SmallPicture after, {
  required Turn turn,
  required Lens lens,
  required (int, int) at,
}) {
  final (width, height) = (before.width, before.height);
  final from = lens.directionOf(before.inFrame(at.$1.toDouble(), at.$2.toDouble()));
  final turned = turn.apply(from);
  if (turned.z <= 0) return null;
  final expected = turned * (1 / turned.z);
  // The derivative of the change from pixels to directions. The frame can have a turn of 90 degrees to the screen.
  final origin = lens.directionOf(Offset.zero);
  final alongX = lens.directionOf(Offset(before.step.toDouble(), 0)) - origin;
  final alongY = lens.directionOf(Offset(0, before.step.toDouble())) - origin;
  final scale = alongX.dot(alongX);
  final change = expected - from;
  final startX = at.$1 + (change.dot(alongX) / scale).round();
  final startY = at.$2 + (change.dot(alongY) / scale).round();
  const margin = _reach + _search;
  if (at.$1 < _reach || at.$1 >= width - _reach || at.$2 < _reach || at.$2 >= height - _reach) return null;
  if (startX < margin || startX >= width - margin || startY < margin || startY >= height - margin) return null;
  final patch = _Patch(before.pixels, width, at.$1, at.$2);
  if (patch.contrast < _minContrast) return null;
  final found = _bestShift(patch, after.pixels, width, startX, startY);
  if (found == null) return null;
  final reached = Offset(startX + found.dx - at.$1, startY + found.dy - at.$2);
  final seen = from + alongX * reached.dx + alongY * reached.dy;
  return (at: seen, x: seen.x - expected.x, y: seen.y - expected.y);
}

/// The samples of a part of a picture, with their mean removed.
class _Patch {
  factory _Patch(Uint8List pixels, int width, int x, int y) {
    final values = Int32List(_samples);
    var (i, sum) = (0, 0);
    for (var dy = -_reach; dy <= _reach; dy += _stride) {
      for (var dx = -_reach; dx <= _reach; dx += _stride) {
        sum += values[i++] = pixels[(y + dy) * width + x + dx];
      }
    }
    return _Patch._(values, sum ~/ _samples);
  }

  const _Patch._(this.values, this.mean);

  static const _samples = (_reach * 2 ~/ _stride + 1) * (_reach * 2 ~/ _stride + 1);

  final Int32List values;
  final int mean;

  double get contrast => values.fold(0, (sum, value) => sum + (value - mean).abs()) / _samples;

  /// Returns the difference to the patch of [pixels] at ([x], [y]). A change of the light has no effect.
  int differenceAt(Uint8List pixels, int width, int x, int y) {
    var (i, sum) = (0, 0);
    for (var dy = -_reach; dy <= _reach; dy += _stride) {
      final row = (y + dy) * width + x;
      for (var dx = -_reach; dx <= _reach; dx += _stride) {
        sum += pixels[row + dx] - values[i++];
      }
    }
    final light = sum ~/ _samples;
    var difference = 0;
    i = 0;
    for (var dy = -_reach; dy <= _reach; dy += _stride) {
      final row = (y + dy) * width + x;
      for (var dx = -_reach; dx <= _reach; dx += _stride) {
        difference += (pixels[row + dx] - values[i++] - light).abs();
      }
    }
    return difference;
  }

  /// Returns the part of the shift that is less than one pixel, for the patch of [pixels] at ([x], [y]).
  ///
  /// The slope of the brightness at each sample tells how far the picture has to move to give the difference. Returns
  /// `null` if the patch has a contrast in one direction only.
  Offset? finerShift(Uint8List pixels, int width, int x, int y) {
    final system = LeastSquares(3);
    var i = 0;
    for (var dy = -_reach; dy <= _reach; dy += _stride) {
      for (var dx = -_reach; dx <= _reach; dx += _stride) {
        final at = (y + dy) * width + x + dx;
        final slopeX = (pixels[at + 1] - pixels[at - 1]) / 2;
        final slopeY = (pixels[at + width] - pixels[at - width]) / 2;
        system.add([slopeX, slopeY, 1], (values[i++] - pixels[at]).toDouble());
      }
    }
    final shift = system.solve();
    if (shift == null) return null;
    return Offset(shift[0].clamp(-0.7, 0.7), shift[1].clamp(-0.7, 0.7));
  }
}

/// Returns the shift of [patch] from ([x], [y]) with the smallest difference, or `null` if no shift is clearly the best.
Offset? _bestShift(_Patch patch, Uint8List pixels, int width, int x, int y) {
  const side = 2 * _search + 1;
  final costs = Int32List(side * side);
  var best = 0;
  for (var i = 0; i < costs.length; i++) {
    costs[i] = patch.differenceAt(pixels, width, x + i % side - _search, y + i ~/ side - _search);
    if (costs[i] < costs[best]) best = i;
  }
  final (column, row) = (best % side, best ~/ side);
  // At the edge of the search, the real minimum can be outside.
  if (column == 0 || row == 0 || column == side - 1 || row == side - 1) return null;
  var second = 1 << 30;
  for (var i = 0; i < costs.length; i++) {
    if ((i % side - column).abs() > 2 || (i ~/ side - row).abs() > 2) second = math.min(second, costs[i]);
  }
  if (costs[best] > second * 0.75) return null;
  final (shiftX, shiftY) = (column - _search, row - _search);
  final rest = patch.finerShift(pixels, width, x + shiftX, y + shiftY);
  return rest == null ? null : Offset(shiftX + rest.dx, shiftY + rest.dy);
}

double _median(List<double> values) => (values..sort())[values.length ~/ 2];
