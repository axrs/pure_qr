import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/decoder_state.dart';
import 'package:pure_qr/src/pattern.dart';
import 'package:pure_qr/src/run_scanner.dart';

const _colors = [true, false, true, false, true];
const _ratios = [1, 1, 3, 1, 1];
const _modules = 7;

/// The same as [kRunVariance], for a diagonal line. It has more noise, so the limit is larger.
const double _diagonalVariance = 1.333;

/// The shortest dark center of a styled finder pattern on a diagonal line, in modules. A round center has 3 modules.
const _minCenterOnDiagonal = 2.4;

/// The longest dark center of a styled finder pattern on a diagonal line, in modules. A square center has 4.2 modules.
const _maxCenterOnDiagonal = 4.9;

/// The shortest light area on each side of the center of a styled finder pattern, in modules.
const _minGapOnDiagonal = 1.0;

/// The smallest module, in pixels, of a styled finder pattern. In a smaller pattern, the noise of the image looks the same.
const _minStyledModuleSize = 2.5;

/// The largest difference of the centers on the two diagonal lines, as a part of the longer center.
const _maxCenterDifference = 0.3;

/// The smallest part of the dark center on a diagonal line on each side of the center point.
const _minCenterSide = 0.3;

/// The smallest number of rows from one scan to the next.
const _minRowStep = 3;

/// The number of rows from one scan to the next after the first candidate.
const _closeRowStep = 2;

/// A code with a height of 97 modules that fills the image gets four scans for each finder pattern.
const _typicalModules = 97;

/// The number of scans that must find a candidate before the search trusts it.
const _minConfirmations = 2;

/// Returns the positions in [bitmap] that can be finder patterns.
///
/// If [exhaustive] is `true`, the function reads all of the bitmap. If not, it stops when it has three candidates that
/// it trusts.
///
/// The height and the width of a pattern are almost the same. A larger [maxStretch] also finds the patterns of a code that
/// the camera sees from the side. It applies only to an exhaustive search.
List<Pattern> collectFinderCandidates(
  Bitmap bitmap, {
  bool exhaustive = false,
  double maxStretch = 1,
  DecoderBuffers? buffers,
}) {
  final found = (buffers?.candidates ?? [])..clear();
  if (exhaustive) {
    _scanAll(bitmap, found, maxStretch: maxStretch);
  } else {
    _scanUntilTrusted(bitmap, found);
  }
  return found;
}

void _scanAll(Bitmap bitmap, List<Pattern> found, {required double maxStretch}) {
  final merger = PatternMerger(found);
  var rowStep = _minRowStep;
  for (var y = rowStep - 1; y < bitmap.height; y += rowStep) {
    _scanRow(bitmap, y, (runs, end) {
      final candidate = _confirm(bitmap, runs, end: (x: end, y: y), maxStretch: maxStretch);
      if (candidate == null) return false;
      merger.merge(candidate);
      rowStep = _closeRowStep;
      return true;
    });
  }
}

void _scanUntilTrusted(Bitmap bitmap, List<Pattern> found) {
  var rowStep = math.max(_minRowStep, 3 * bitmap.height ~/ (4 * _typicalModules));
  var hasJumped = false;
  var isDone = false;
  for (var y = rowStep - 1; y < bitmap.height && !isDone; y += rowStep) {
    _scanRow(bitmap, y, (runs, end) {
      final candidate = _confirm(bitmap, runs, end: (x: end, y: y));
      if (candidate == null) return false;
      mergePattern(found, candidate);
      rowStep = _closeRowStep;
      final jump = hasJumped ? null : _rowsToThirdPattern(found);
      isDone = isDone || (hasJumped && _hasTrustedTrio(found));
      hasJumped = hasJumped || jump != null;
      y += math.max(0, (jump ?? 0) - runs[2] - _closeRowStep);
      return true;
    });
  }
}

/// Calls [onRuns] for each sequence of five runs in the row [y] that can be a finder pattern.
///
/// The function gets the lengths of the runs and the position after the last run. It returns `true` if the sequence is a
/// pattern. The next pattern then starts after this sequence.
///
/// This does the same as `scanLine`, but reads 32 pixels at a time. Most images have many more runs than patterns, so a
/// short test first removes the sequences that cannot be a pattern.
void _scanRow(Bitmap bitmap, int y, bool Function(Int32List runs, int end) onRuns) {
  final Bitmap(:width, valueWords: words, wordsPerRow: perRow) = bitmap;
  // The positions where the color changes, from the oldest to the newest.
  var (p0, p1, p2, p3, p4) = (0, 0, 0, 0, 0);
  var previous = 0;
  for (var i = 0; i <= perRow; i++) {
    // After the last pixel, the row is light. Thus the last run also gets an end.
    final word = i < perRow ? words[y * perRow + i] : 0;
    var changes = (word ^ (word << 1 | previous >> 31)) & 0xFFFFFFFF;
    previous = word;
    for (; changes != 0; changes &= changes - 1) {
      final end = 32 * i + (changes & -changes).bitLength - 1;
      final runs = (p1 - p0, p2 - p1, p3 - p2, p4 - p3, end - p4);
      if ((word >> (end & 31)) & 1 == 0 && _canBeFinder(runs) && !_isCut(runs, end: end, width: width)) {
        final lengths = Int32List.fromList([runs.$1, runs.$2, runs.$3, runs.$4, runs.$5]);
        if (onRuns(lengths, end)) (p1, p2, p3, p4) = (end, end, end, end);
      }
      (p0, p1, p2, p3, p4) = (p1, p2, p3, p4, end);
    }
  }
}

/// The lengths of five runs in a row: dark, light, dark, light, dark.
typedef _Runs = (int, int, int, int, int);

/// Returns `true` if the last run has only one pixel, at the edge. The pattern can then continue outside the image.
@pragma('vm:prefer-inline')
bool _isCut(_Runs runs, {required int end, required int width}) => end == width && runs.$5 == 1;

/// Returns `false` if the five runs are not a finder pattern. The result `true` is not sure: see [_isFinder].
@pragma('vm:prefer-inline')
bool _canBeFinder(_Runs runs) {
  final (a, b, c, d, e) = runs;
  final total = a + b + c + d + e;
  // The noise of an image has many short sequences.
  if (total < _modules) return false;
  // The expected length of the middle run is 3/7 of the total, and the limit of its error is 3/14.
  if (14 * c < 3 * total || 14 * c > 9 * total) return false;
  return _canBeModule(a, total) && _canBeModule(b, total) && _canBeModule(d, total) && _canBeModule(e, total);
}

@pragma('vm:prefer-inline')
bool _canBeModule(int length, int total) => 14 * length >= total && 14 * length <= 3 * total;

/// Returns the pattern with the horizontal [runs] if the vertical line and the diagonal line through it agree.
Pattern? _confirm(Bitmap bitmap, Int32List runs, {required BitmapPoint end, double maxStretch = 1}) {
  if (!_isFinder(runs)) return null;
  final column = centerOfRuns(runs, end: end.x).toInt();
  final offsetY = _measureLine(bitmap, runs, center: (x: column, y: end.y), step: (x: 0, y: 1), maxStretch: maxStretch);
  if (offsetY == null) return null;
  final y = offsetY + end.y;
  final offsetX = _measureLine(bitmap, runs, center: (x: column, y: y.toInt()), step: (x: 1, y: 0));
  if (offsetX == null) return null;
  final x = offsetX + column;
  final center = (x: x.toInt(), y: y.toInt());
  final moduleSize = totalOf(runs) / _modules;
  if (!_isFinderOnDiagonal(bitmap, center) && !_hasCenterOnDiagonals(bitmap, center, moduleSize, middle: runs[2])) {
    return null;
  }
  return Pattern(x: x, y: y, moduleSize: moduleSize);
}

/// Returns the distance from [center] to the center of the finder pattern on the line in the direction [step].
double? _measureLine(
  Bitmap bitmap,
  Int32List horizontal, {
  required BitmapPoint center,
  required BitmapPoint step,
  double maxStretch = 1,
}) {
  final runs = Int32List(_colors.length);
  final end = measureRuns(
    bitmap,
    runs,
    center: center,
    step: step,
    pattern: _colors,
    maxLength: (horizontal[2] * maxStretch).toInt(),
  );
  if (end == null || !_canAgree(totalOf(runs), totalOf(horizontal), maxStretch: maxStretch)) return null;
  return _isFinder(runs) ? centerOfRuns(runs, end: end) : null;
}

/// Returns `true` if [length] and [expected] can be the two sides of one pattern.
bool _canAgree(int length, int expected, {required double maxStretch}) {
  if (maxStretch == 1) return isSimilarLength(length, expected: expected);
  return length <= expected * maxStretch && expected <= length * maxStretch;
}

bool _isFinderOnDiagonal(Bitmap bitmap, BitmapPoint center) {
  final runs = Int32List(_colors.length);
  final end = measureRuns(bitmap, runs, center: center, step: (x: 1, y: 1), pattern: _colors);
  return end != null && _isFinder(runs, varianceFactor: _diagonalVariance);
}

/// Returns `true` if the two diagonal lines through [center] cross the dark center of a styled finder pattern.
///
/// Some styles draw the ring of the pattern as a thin circle with four dots, or as four bars with open corners. Then the
/// diagonal line does not cross the ring. On the two diagonal lines, the center must have a light area on each side.
///
/// The two centers must have almost the same length, and agree with the [middle] run of the horizontal line.
bool _hasCenterOnDiagonals(Bitmap bitmap, BitmapPoint center, double moduleSize, {required int middle}) {
  if (moduleSize < _minStyledModuleSize || !bitmap.get(x: center.x, y: center.y)) return false;
  final first = _centerOnDiagonal(bitmap, center, moduleSize, step: (x: 1, y: 1));
  final second = first == null ? null : _centerOnDiagonal(bitmap, center, moduleSize, step: (x: 1, y: -1));
  if (first == null || second == null) return false;
  final across = middle / moduleSize;
  bool agrees(double length) =>
      length >= _minCenterOnDiagonal * across / 3 && length <= _maxCenterOnDiagonal * across / 3;
  return (first - second).abs() <= _maxCenterDifference * math.max(first, second) && agrees(first) && agrees(second);
}

/// Returns the length of the dark center on the diagonal line in the direction [step], in modules.
///
/// Returns `null` if a light area does not follow the center on the two sides, or if [center] is not near the middle.
double? _centerOnDiagonal(Bitmap bitmap, BitmapPoint center, double moduleSize, {required BitmapPoint step}) {
  // One step on a diagonal line moves the square root of 2 pixels.
  final unit = moduleSize / math.sqrt2;
  final gap = (_minGapOnDiagonal * unit).ceil();
  final forward = _darkThenLight(bitmap, center, step: step, gap: gap);
  final back = _darkThenLight(bitmap, center, step: (x: -step.x, y: -step.y), gap: gap);
  if (forward == null || back == null) return null;
  final length = forward + back - 1;
  return math.min(forward, back) >= _minCenterSide * length ? length / unit : null;
}

/// Returns the number of dark pixels from [from] in the direction [step], or `null` if [gap] light pixels do not follow.
///
/// A pixel outside the bitmap is light.
int? _darkThenLight(Bitmap bitmap, BitmapPoint from, {required BitmapPoint step, required int gap}) {
  var (:x, :y) = from;
  var dark = 0;
  for (; bitmap.isInside(x: x, y: y) && bitmap.get(x: x, y: y); x += step.x, y += step.y) {
    dark++;
  }
  for (var i = 0; i < gap; i++, x += step.x, y += step.y) {
    if (bitmap.isInside(x: x, y: y) && bitmap.get(x: x, y: y)) return null;
  }
  return dark;
}

bool _isFinder(Int32List runs, {double varianceFactor = kRunVariance}) {
  final total = totalOf(runs);
  if (total < _modules) return false;
  return hasRatios(runs, ratios: _ratios, moduleSize: total / _modules, varianceFactor: varianceFactor);
}

bool _isTrusted(Pattern pattern) => pattern.count >= _minConfirmations;

/// Returns the distance to the rows of the third pattern, or `null` if there are not two patterns to trust.
///
/// The first two patterns are at the top of the code. The difference of their distances gives the rows with no pattern.
int? _rowsToThirdPattern(List<Pattern> found) {
  final trusted = found.where(_isTrusted).take(2).toList();
  if (trusted.length < 2) return null;
  final [first, second] = trusted;
  return ((first.x - second.x).abs() - (first.y - second.y).abs()).abs() ~/ 2;
}

/// Returns `true` if there are three patterns to trust, and all the patterns have almost the same module size.
bool _hasTrustedTrio(List<Pattern> found) {
  final trusted = found.where(_isTrusted);
  if (trusted.length < 3) return false;
  final total = trusted.fold(0.0, (sum, pattern) => sum + pattern.moduleSize);
  final average = total / found.length;
  final deviation = found.fold(0.0, (sum, pattern) => sum + (pattern.moduleSize - average).abs());
  return deviation <= 0.05 * total;
}
