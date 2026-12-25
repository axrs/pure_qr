import 'dart:math' as math;

import 'package:pure_codes/src/core/gray_view.dart';
import 'package:pure_codes/src/core/image_point.dart';
import 'package:pure_codes/src/core/quad.dart';
import 'package:pure_codes/src/datamatrix/l_finder.dart';

/// The largest angle between a dotted line and the solid line on the opposite side.
const _maxAngle = 0.45;

/// The number of steps to [_maxAngle].
const _angleSteps = 45;

/// The number of positions that the finder reads for each module.
const _readsPerModule = 4;

/// The smallest part of the expected number of alternate modules that a dotted line must have.
const _minDots = 0.4;

/// The smallest change of the brightness between two modules.
const _minChange = 8;

/// Returns the corners of the code with the solid [lines], or `null` if there are no dotted lines on the other sides.
///
/// The corners are the top left, top right, bottom right and bottom left corner. The function turns a line around the
/// end of each solid line, until the line goes through the most modules with alternate colors.
Quad? findDottedCorners(SolidLines lines, GrayView gray) {
  final (:top, :corner, :right, :moduleSide) = lines;
  final upper = _bestLine(top, along: (corner, right), gray: gray, moduleSide: moduleSide);
  final side = _bestLine(right, along: (corner, top), gray: gray, moduleSide: moduleSide);
  if (upper == null || side == null) return null;
  final fourth = crossingOf((top, upper), (right, side));
  if (fourth == null) return null;
  final corners = [top, fourth, right, corner];
  final area = areaOf(corners).abs();
  final expected = 2 * areaOf([top, corner, right]).abs();
  return area > expected / 2 && area < 2 * expected ? corners : null;
}

/// Returns the end of the dotted line that starts at [start], or `null` if there is none.
///
/// The solid line [along] is on the opposite side of the code, so it has almost the same direction and length.
ImagePoint? _bestLine(
  ImagePoint start, {
  required (ImagePoint, ImagePoint) along,
  required GrayView gray,
  required double moduleSide,
}) {
  final (from, to) = along;
  final (dx, dy) = (to.x - from.x, to.y - from.y);
  final length = math.sqrt(dx * dx + dy * dy);
  // Go through the middle of the modules, which is toward the solid line.
  final gap = distanceBetween(start, from);
  final inner = (x: (from.x - start.x) / gap * moduleSide / 2, y: (from.y - start.y) / gap * moduleSide / 2);
  ImagePoint? best;
  var bestContrast = 0.0;
  for (var step = -_angleSteps; step <= _angleSteps; step++) {
    final angle = _maxAngle * step / _angleSteps;
    final (cosine, sine) = (math.cos(angle), math.sin(angle));
    final direction = (x: dx * cosine - dy * sine, y: dx * sine + dy * cosine);
    final first = (x: start.x + inner.x, y: start.y + inner.y);
    final (:count, :contrast) = _dotsOn(gray, first, direction, reads: (length / moduleSide * _readsPerModule).round());
    if (count < _minDots * length / moduleSide || contrast <= bestContrast) continue;
    (best, bestContrast) = ((x: start.x + direction.x, y: start.y + direction.y), contrast);
  }
  return best;
}

/// Returns the number of modules with a different color than the module before them, on a line with [direction].
///
/// The `contrast` is the sum of the changes of the brightness. It is the largest in the middle of the modules. A line
/// with longer runs gets lower values, because these runs are not from a dotted line.
({int count, double contrast}) _dotsOn(
  GrayView gray,
  ImagePoint first,
  ImagePoint direction, {
  required int reads,
}) {
  double at(int i) => gray.at(first.x + direction.x * i / reads, first.y + direction.y * i / reads);
  var (count, contrast) = (0, 0.0);
  var (start, sign) = (0, 0);
  var (extreme, before) = (at(0), at(0));
  for (var i = 1; i <= reads; i++) {
    final value = at(i);
    final change = value - extreme;
    if (change.sign == sign) extreme = value;
    if (change.sign == sign || change.abs() <= _minChange) continue;
    // The run between the last two changes of the direction is complete.
    final weight = i - start <= 2 * _readsPerModule ? 1 : -1;
    count += weight;
    contrast += weight * (extreme - before).abs();
    (start, sign, before, extreme) = (i, change.sign.toInt(), extreme, value);
  }
  return (count: count, contrast: contrast);
}
