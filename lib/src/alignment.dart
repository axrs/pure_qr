import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/pattern.dart';
import 'package:pure_qr/src/run_scanner.dart';

const _colors = [false, true, false];
const _ratios = [1, 1, 1];
const _modules = 3;

typedef _Area = ({int left, int right, int top, int bottom});

/// Finds the alignment pattern near the estimated position [est].
///
/// The search goes [allowanceFactor] modules in each direction. It starts in the middle, so that the nearest rows come
/// first.
///
/// Throws an [Exception] if the area in the image is too small, or if it has no alignment pattern.
Pattern findAlignment({required Bitmap bm, required Pattern est, required double allowanceFactor}) {
  final area = _areaAround(bm, est, allowance: (allowanceFactor * est.moduleSize).toInt());
  _checkArea(area, moduleSize: est.moduleSize);
  final found = <Pattern>[];
  for (var i = 0; i <= area.bottom - area.top; i++) {
    final y = _rowFromMiddle(area, i);
    scanLine(
      bm,
      y: y,
      xStart: area.left,
      xEnd: area.right + 1,
      pattern: _colors,
      onRuns: (runs, end) {
        final candidate = _confirm(bm, runs, end: (x: end, y: y), moduleSize: est.moduleSize);
        if (candidate != null) mergePattern(found, candidate);
        return candidate != null;
      },
    );
    if (found.isNotEmpty) return found.first;
  }
  throw Exception('Alignment pattern not found');
}

_Area _areaAround(Bitmap bitmap, Pattern estimate, {required int allowance}) => (
  left: math.max(0, (estimate.x - allowance).toInt()),
  right: math.min(bitmap.width - 1, (estimate.x + allowance).toInt()),
  top: math.max(0, (estimate.y - allowance).toInt()),
  bottom: math.min(bitmap.height - 1, (estimate.y + allowance).toInt()),
);

void _checkArea(_Area area, {required double moduleSize}) {
  final side = math.min(area.right - area.left, area.bottom - area.top);
  if (side < moduleSize * _modules) throw Exception('Alignment search area too small');
}

/// Returns the row with this [index]. The order is from the middle of [area] to its edges.
int _rowFromMiddle(_Area area, int index) {
  final distance = (index + 1) ~/ 2;
  final y = area.top + (area.bottom - area.top) ~/ 2 + (index.isOdd ? -distance : distance);
  // An even number of rows has one more row below the middle than above it.
  return y < area.top ? area.bottom : y;
}

/// Returns the pattern with the horizontal [runs] if the vertical line through it agrees.
Pattern? _confirm(Bitmap bitmap, Int32List runs, {required BitmapPoint end, required double moduleSize}) {
  if (!hasRatios(runs, ratios: _ratios, moduleSize: moduleSize)) return null;
  final x = centerOfRuns(runs, end: end.x);
  final vertical = Int32List(_colors.length);
  final steps = measureRuns(
    bitmap,
    vertical,
    center: (x: x.toInt(), y: end.y),
    step: (x: 0, y: 1),
    pattern: _colors,
    maxLength: 2 * runs[1],
  );
  if (steps == null || !isSimilarLength(totalOf(vertical), expected: totalOf(runs))) return null;
  if (!hasRatios(vertical, ratios: _ratios, moduleSize: moduleSize)) return null;
  return Pattern(
    x: x,
    y: centerOfRuns(vertical, end: steps + end.y),
    moduleSize: totalOf(runs) / _modules,
  );
}
