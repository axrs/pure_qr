import 'dart:math' as math;

import 'package:pure_codes/src/core/bitmap.dart';
import 'package:pure_codes/src/core/image_point.dart';
import 'package:pure_codes/src/core/median.dart';
import 'package:pure_codes/src/core/quad.dart';

/// The two solid lines of a Data Matrix: the end of the left line, the corner, and the end of the bottom line.
///
/// The three points are clockwise in the image or not, because the code can be mirrored.
typedef SolidLines = ({ImagePoint top, ImagePoint corner, ImagePoint right, double moduleSide});

/// The largest part of the area of an outline that a missing corner can have. Blur and noise make a corner round.
const _maxCorner = 0.012;

/// The number of positions on a line where the finder measures its width.
const _samples = 32;

/// The smallest part of the positions of a line that must have the color of the code.
const _minSolid = 0.85;

/// The limits of the length of a line, in modules. The sizes of a code are from 8 to 144 modules.
const _minLength = 6.0;
const _maxLength = 170.0;

/// The smallest side of a module, in pixels.
const _minModuleSide = 1.2;

/// Returns the corners of [outline] at which two solid lines with the color [isDark] meet.
Iterable<SolidLines> findSolidLines(Bitmap bitmap, List<ImagePoint> outline, {required bool isDark}) sync* {
  final corners = withoutShortSides(outline, maxPart: _maxCorner);
  if (corners.length < 3) return;
  final sides = [
    for (final (i, start) in corners.indexed)
      _widthOf(bitmap, start, corners[(i + 1) % corners.length], isDark: isDark),
  ];
  for (final (i, corner) in corners.indexed) {
    final (first, second) = (sides[(i - 1) % corners.length], sides[i]);
    if (first == null || second == null || math.max(first, second) > 2.5 * math.min(first, second)) continue;
    yield (
      top: corners[(i - 1) % corners.length],
      corner: corner,
      right: corners[(i + 1) % corners.length],
      moduleSide: (first + second) / 2,
    );
  }
}

/// Returns the width of the line from [start] to [end] at the edge of a shape, or `null` if the line is not solid.
///
/// In a line of a code, the module next to the line is light at half of the positions. There, the width is one module.
double? _widthOf(Bitmap bitmap, ImagePoint start, ImagePoint end, {required bool isDark}) {
  final length = distanceBetween(start, end);
  if (length < _minLength * _minModuleSide) return null;
  // The shape is clockwise, so the inner side is on the right of the line.
  final inner = (x: (start.y - end.y) / length, y: (end.x - start.x) / length);
  final widths = <double>[];
  for (var i = 0; i < _samples; i++) {
    final part = 0.05 + 0.9 * i / (_samples - 1);
    final edge = (x: start.x + part * (end.x - start.x), y: start.y + part * (end.y - start.y));
    final width = _runFrom(bitmap, edge, inner, limit: length, isDark: isDark);
    if (width != null) widths.add(width);
  }
  if (widths.length < _minSolid * _samples) return null;
  final width = valueAtRank(.fromList(widths), widths.length ~/ 4);
  return width >= _minModuleSide && length >= _minLength * width && length <= _maxLength * width ? width : null;
}

/// Returns the length of the first run with the color of the code, from [edge] in the direction [inner].
double? _runFrom(Bitmap bitmap, ImagePoint edge, ImagePoint inner, {required double limit, required bool isDark}) {
  double? first;
  for (var distance = -1.0; distance <= limit / 4; distance += 0.5) {
    final (x, y) = ((edge.x + inner.x * distance).floor(), (edge.y + inner.y * distance).floor());
    final isOn = bitmap.isInside(x: x, y: y) && bitmap.get(x: x, y: y) == isDark;
    if (isOn) first ??= distance;
    if (!isOn && first != null) return distance - first;
    if (first == null && distance > 2 + 0.04 * limit) return null;
  }
  return first == null ? null : limit / 4 - first;
}
