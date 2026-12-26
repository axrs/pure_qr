import 'package:pure_codes/src/barcode/line_elements.dart';
import 'package:pure_codes/src/barcode/scan_line.dart';
import 'package:pure_codes/src/core/image_point.dart';
import 'package:pure_codes/src/pdf417/pdf417_table.dart';

/// The largest difference of an element of a guard, in modules, without the width that the ink adds.
const _maxDifference = 0.8;

/// The largest width that the ink adds to a bar or removes from it, in modules.
const _maxGain = 0.7;

/// The largest difference between the size of the modules at the two ends of a line. It comes from a tilt.
const _maxGrowth = 2.5;

/// The smallest distance between the two wide bars, in modules. It is for a code with one column.
const _minDistance = 60;

/// The wide bars at the start and at the end of a code, on one line.
///
/// The points are the middles of the two bars. The `startModule` and the `endModule` are the widths of a module there, in
/// pixels.
typedef GuardPair = ({ImagePoint start, ImagePoint end, double startModule, double endModule});

/// Returns the pairs of guards on [line], from left to right and from right to left.
Iterable<GuardPair> findGuards(ScanLine line, LineElements elements) sync* {
  final length = elements.edges.last;
  yield* _pairsOn(elements, line.pointAt);
  final reversed = elements.reversed;
  yield* _pairsOn(reversed, (position) => line.pointAt(length - position));
}

Iterable<GuardPair> _pairsOn(LineElements elements, ImagePoint Function(double position) pointAt) sync* {
  ({double middle, double module})? start;
  for (var i = 1; i + 8 < elements.length; i += 2) {
    // The two guards start with a bar that is much wider than the space after it.
    final wide = elements.widthOf(i);
    if (wide < 3 * elements.widthOf(i + 1)) continue;
    final middle = elements.edges[i] + wide / 2;
    final module = elements.spanOf(i, 8) / kPdf417Modules;
    if (isGuard(elements, i, kPdf417Start)) {
      start = (middle: middle, module: module);
    } else if (start != null && isGuard(elements, i, kPdf417Stop)) {
      final ratio = module / start.module;
      if (ratio > _maxGrowth || ratio < 1 / _maxGrowth) continue;
      if (middle - start.middle < _minDistance * (module + start.module) / 2) continue;
      yield (start: pointAt(start.middle), end: pointAt(middle), startModule: start.module, endModule: module);
      start = null;
    }
  }
}

/// Returns `true` if the elements from the bar [first] have the widths of [guard].
bool isGuard(LineElements elements, int first, List<int> guard) {
  if (first < 0 || first + guard.length > elements.length) return false;
  final module = elements.spanOf(first, 8) / kPdf417Modules;
  var gain = 0.0;
  for (final (i, width) in guard.take(8).indexed) {
    final difference = elements.widthOf(first + i) / module - width;
    gain += (i.isEven ? difference : -difference) / 8;
  }
  if (gain.abs() > _maxGain) return false;
  return guard.indexed.every((entry) {
    final (i, width) = entry;
    return (elements.widthOf(first + i) / module - width - (i.isEven ? gain : -gain)).abs() <= _maxDifference;
  });
}
