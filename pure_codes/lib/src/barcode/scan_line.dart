import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_codes/src/core/gray_view.dart';
import 'package:pure_codes/src/core/image_point.dart';

/// The angles of the lines, in degrees. A line reads a code if it goes through all of its bars, so the angle does not
/// have to be exact. Most codes are almost horizontal or vertical, so these angles come first.
const _angles = [0, 90, 15, 165, 75, 105, 30, 150, 60, 120, 45, 135];

/// The number of lines on the shorter side of an image.
const _linesPerSide = 128;

/// The smallest distance between two lines, in pixels.
const _minSpacing = 2.0;

/// A straight line through an image, from one side to another.
final class ScanLine {
  /// Creates a line from [start] in the direction ([dx], [dy]), which has the length 1.
  const ScanLine(this.start, {required this.dx, required this.dy, required this.length});

  /// The first position of the line.
  final ImagePoint start;

  /// The horizontal part of the direction.
  final double dx;

  /// The vertical part of the direction.
  final double dy;

  /// The length in pixels.
  final int length;

  /// Returns the position at a [distance] from the start.
  ImagePoint pointAt(double distance) => (x: start.x + distance * dx, y: start.y + distance * dy);

  /// Returns the brightness at each pixel of the line. Each value is the average of [width] pixels across the line.
  ///
  /// The average removes noise, because the pixels across the line are almost along the bars of a code.
  Float64List read(GrayView gray, {int width = 1}) {
    final values = Float64List(length);
    for (var k = 0; k < width; k++) {
      final offset = k - (width - 1) / 2;
      final (x, y) = (start.x - offset * dy, start.y + offset * dx);
      for (var i = 0; i < length; i++) {
        values[i] += gray.at(x + (i + 0.5) * dx, y + (i + 0.5) * dy) / width;
      }
    }
    return values;
  }
}

/// Returns the distance between two lines in an image of [width] x [height] pixels.
double spacingOf(int width, int height) => math.max(_minSpacing, math.min(width, height) / _linesPerSide);

/// Returns lines through an image of [width] x [height] pixels, in 12 directions.
Iterable<ScanLine> scanLinesOf(int width, int height) sync* {
  final spacing = spacingOf(width, height);
  for (final angle in _angles) {
    final (dx, dy) = (math.cos(angle * math.pi / 180), math.sin(angle * math.pi / 180));
    // The largest distance between the center of the image and a line that touches the image.
    final reach = (width * dy.abs() + height * dx.abs()) / 2;
    for (var offset = spacing / 2 - reach; offset < reach; offset += spacing) {
      final middle = (x: width / 2 - offset * dy, y: height / 2 + offset * dx);
      if (_clip(middle, dx: dx, dy: dy, size: (width, height)) case final line?) yield line;
    }
  }
}

/// Returns the part of the line through [middle] that is in the image.
ScanLine? _clip(ImagePoint middle, {required double dx, required double dy, required (int, int) size}) {
  var (from, to) = (double.negativeInfinity, double.infinity);
  for (final (position, step, side) in [(middle.x, dx, size.$1), (middle.y, dy, size.$2)]) {
    if (step.abs() < 1e-9) continue;
    final (a, b) = (-position / step, (side - position) / step);
    from = math.max(from, math.min(a, b));
    to = math.min(to, math.max(a, b));
  }
  final length = (to - from).floor();
  if (length < 1) return null;
  return ScanLine((x: middle.x + from * dx, y: middle.y + from * dy), dx: dx, dy: dy, length: length);
}
