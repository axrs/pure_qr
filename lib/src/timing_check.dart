import 'dart:math' as math;

import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/image_point.dart';
import 'package:pure_qr/src/pattern.dart';

/// The distance from the center of a finder pattern to the row and the column of the timing patterns, in modules.
const _timingOffset = 3.0;

/// Returns the part of the expected color changes on the better of the two timing patterns. It is 1 for a perfect code.
///
/// The check is fast, so it can reject three patterns that are not one code before the decoder reads the modules.
double timingShare(Bitmap bitmap, FinderPoints trio, {required int size}) {
  final (topLeft, topRight, bottomLeft) = trio;
  final right = _stepTo(topRight, from: topLeft, size: size);
  final down = _stepTo(bottomLeft, from: topLeft, size: size);
  ImagePoint near(Pattern pattern, double u, double v) =>
      (x: pattern.x + u * right.x + v * down.x, y: pattern.y + u * right.y + v * down.y);

  final start = near(topLeft, _timingOffset, _timingOffset);
  final row = _countChanges(bitmap, start, near(topRight, -_timingOffset, _timingOffset));
  final column = _countChanges(bitmap, start, near(bottomLeft, _timingOffset, -_timingOffset));
  return math.max(_shareOf(row, expected: size - 13), _shareOf(column, expected: size - 13));
}

/// Returns the step of one module in the direction to [pattern].
ImagePoint _stepTo(Pattern pattern, {required Pattern from, required int size}) =>
    (x: (pattern.x - from.x) / (size - 7), y: (pattern.y - from.y) / (size - 7));

/// Returns a value from 0 to 1. Too many changes are as wrong as too few.
double _shareOf(int changes, {required int expected}) => changes > expected ? expected / changes : changes / expected;

/// Returns the number of color changes on a line that starts on a dark module. The part outside the image has none.
int _countChanges(Bitmap bitmap, ImagePoint from, ImagePoint to) {
  final steps = math.max((to.x - from.x).abs(), (to.y - from.y).abs()).ceil();
  var changes = 0;
  var isDark = true;
  for (var i = 0; i <= steps; i++) {
    final x = (from.x + (to.x - from.x) * i / steps).toInt();
    final y = (from.y + (to.y - from.y) * i / steps).toInt();
    if (!bitmap.isInside(x: x, y: y) || bitmap.get(x: x, y: y) == isDark) continue;
    isDark = !isDark;
    changes++;
  }
  return changes;
}
