import 'dart:math' as math;

import 'package:pure_codes/src/core/gray_view.dart';
import 'package:pure_codes/src/core/image_point.dart';

/// The number of steps for each module along a bar.
const _stepsPerModule = 2;

/// The largest light gap in a bar, in modules. It can come from a scratch. The quiet zone has two modules or more.
const _maxGap = 6;

/// The largest change of the position of the bar for each step, in comparison with the step.
const _maxSlope = 1.2;

/// The smallest difference between the bar and the light areas next to it.
const _minContrast = 12;

/// Follows a wide bar from the point [middle] in the two directions, and returns its two ends.
///
/// The code goes in the direction from [middle] to [across]. The bar has a width of [width] pixels in that direction. The
/// first end is the top end for a reader of the code.
({ImagePoint top, ImagePoint bottom})? trackBar(
  GrayView gray,
  ImagePoint middle, {
  required ImagePoint across,
  required double width,
}) {
  final length = distanceBetween(middle, across);
  final direction = (x: (across.x - middle.x) / length, y: (across.y - middle.y) / length);
  final threshold = _thresholdAt(gray, middle, direction, width: width);
  if (threshold == null) return null;
  final tracker = _Tracker(gray, direction, width: width, threshold: threshold);
  return (top: tracker.endFrom(middle, -1), bottom: tracker.endFrom(middle, 1));
}

/// Returns the brightness between the bar and the areas next to it.
double? _thresholdAt(GrayView gray, ImagePoint middle, ImagePoint direction, {required double width}) {
  final dark = gray.at(middle.x, middle.y);
  final light = [
    for (final side in const [-0.75, 0.75])
      gray.at(middle.x + side * width * direction.x, middle.y + side * width * direction.y),
  ].reduce(math.max);
  return light - dark < _minContrast ? null : (dark + light) / 2;
}

final class _Tracker {
  const _Tracker(this._gray, this._direction, {required this._width, required this._threshold});

  final GrayView _gray;
  final ImagePoint _direction;
  final double _width;
  final double _threshold;

  /// Returns the last point of the bar, if the tracker goes down ([sign] is 1) or up ([sign] is -1).
  ImagePoint endFrom(ImagePoint middle, int sign) {
    final module = _width / 8;
    final step = module / _stepsPerModule;
    // The direction down is 90 degrees clockwise from the direction of the code.
    final down = (x: -_direction.y * step * sign, y: _direction.x * step * sign);
    var (last, slope, missing) = (middle, 0.0, 0);
    while (missing <= _maxGap * _stepsPerModule) {
      final count = missing + 1;
      final next = _moved(_moved(last, down, count.toDouble()), _direction, count * slope);
      if (next.x < 0 || next.y < 0 || next.x > _gray.width || next.y > _gray.height) break;
      final offset = _offsetAt(next);
      if (offset == null) {
        missing++;
        continue;
      }
      // Change the slope slowly, so that noise does not move the tracker away from the bar.
      slope = (slope + 0.15 * offset / count).clamp(-_maxSlope * step, _maxSlope * step);
      last = _moved(next, _direction, 0.5 * offset);
      missing = 0;
    }
    return last;
  }

  ImagePoint _moved(ImagePoint point, ImagePoint direction, double distance) =>
      (x: point.x + distance * direction.x, y: point.y + distance * direction.y);

  /// Returns the distance from [point] to the middle of the bar, or `null` if there is no bar with the correct width.
  double? _offsetAt(ImagePoint point) {
    bool isDark(double distance) =>
        _gray.at(point.x + distance * _direction.x, point.y + distance * _direction.y) < _threshold;
    if (!isDark(0) && !isDark(_width / 8) && !isDark(-_width / 8)) return null;
    double edgeAt(int side) {
      var distance = _width / 8;
      while (distance < _width && isDark(side * distance)) {
        distance += 0.5;
      }
      return distance;
    }

    final (left, right) = (edgeAt(-1), edgeAt(1));
    final total = left + right;
    return total < 0.6 * _width || total > 1.5 * _width ? null : (right - left) / 2;
  }
}
