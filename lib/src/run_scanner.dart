import 'dart:typed_data';

import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/pattern.dart';

// A finder pattern and an alignment pattern are a sequence of dark and light runs. The functions of this file find such
// a sequence in a line of pixels.

/// The limit for the difference between a run and its expected length is the module size divided by this value.
const double kRunVariance = 2;

/// Scans the pixels of row [y] from [xStart] to [xEnd], and calls [onRuns] for each sequence of runs.
///
/// The colors of the runs are in [pattern]. The function [onRuns] gets the lengths of the runs and the position after
/// the last run. It returns `true` if the sequence is a pattern. If not, the scan continues with the third run, so that
/// it finds a pattern that starts there.
void scanLine(
  Bitmap bitmap, {
  required int y,
  required int xStart,
  required int xEnd,
  required List<bool> pattern,
  required bool Function(Int32List runs, int end) onRuns,
}) {
  final runs = Int32List(pattern.length);
  final last = pattern.length - 1;
  var current = 0;
  var x = xStart == 0 ? 0 : xStart + bitmap.scanRun(x: xStart, y: y, xEnd: xEnd, v: pattern.first);
  for (; x < xEnd; x++) {
    if (bitmap.get(x: x, y: y) == pattern[current]) {
      final length = bitmap.scanRun(x: x, y: y, xEnd: xEnd, v: pattern[current]);
      runs[current] += length;
      x += length - 1;
      if (x != bitmap.width - 1) continue;
      x++;
    }
    if (current == last) {
      current = _startNext(runs, isFound: onRuns(runs, x));
    } else {
      runs[++current]++;
    }
  }
}

/// Prepares [runs] for the next sequence, and returns the index of its current run.
int _startNext(Int32List runs, {required bool isFound}) {
  if (isFound) {
    runs.fillRange(0, runs.length, 0);
    return 0;
  }
  final current = runs.length - 2;
  for (var i = 0; i < current; i++) {
    runs[i] = runs[i + 2];
  }
  runs[current] = 1;
  runs[current + 1] = 0;
  return current;
}

/// Measures the runs of [pattern] through [center], in the direction [step] and in the opposite direction.
///
/// The function adds the lengths to [runs]. It returns the number of steps from the center to the end of the last run, or
/// `null` if a run is missing or is longer than [maxLength]. The limit does not apply to the center run.
int? measureRuns(
  Bitmap bitmap,
  Int32List runs, {
  required BitmapPoint center,
  required BitmapPoint step,
  required List<bool> pattern,
  int? maxLength,
}) {
  final back = (x: -step.x, y: -step.y);
  final next = (x: center.x + step.x, y: center.y + step.y);
  final toStart = _walkRuns(bitmap, runs, from: center, step: back, direction: -1, pattern: pattern, max: maxLength);
  if (toStart == null) return null;
  final toEnd = _walkRuns(bitmap, runs, from: next, step: step, direction: 1, pattern: pattern, max: maxLength);
  return toEnd == null ? null : toEnd + 1;
}

/// Adds the pixels to [runs], from the center run to the first run or the last run, and returns the number of pixels.
int? _walkRuns(
  Bitmap bitmap,
  Int32List runs, {
  required BitmapPoint from,
  required BitmapPoint step,
  required int direction,
  required List<bool> pattern,
  required int? max,
}) {
  final center = pattern.length ~/ 2;
  var (:x, :y) = from;
  var steps = 0;
  for (var i = center; i >= 0 && i < pattern.length; i += direction) {
    for (; bitmap.isInside(x: x, y: y) && bitmap.get(x: x, y: y) == pattern[i]; x += step.x, y += step.y) {
      runs[i]++;
      steps++;
    }
    if (runs[i] == 0) return null;
    if (max != null && i != center && runs[i] > max) return null;
  }
  return steps;
}

/// Returns `true` if each run has almost the length that [ratios] gives for [moduleSize].
bool hasRatios(
  Int32List runs, {
  required List<int> ratios,
  required double moduleSize,
  double varianceFactor = kRunVariance,
}) {
  final variance = moduleSize / varianceFactor;
  for (var i = 0; i < runs.length; i++) {
    if ((ratios[i] * moduleSize - runs[i]).abs() >= ratios[i] * variance) return false;
  }
  return true;
}

/// Returns the sum of the lengths of [runs].
int totalOf(Int32List runs) {
  var total = 0;
  for (final run in runs) {
    total += run;
  }
  return total;
}

/// Returns `true` if the length [total] of a pattern is almost the same as its length [expected] in another direction.
bool isSimilarLength(int total, {required int expected}) => 5 * (total - expected).abs() < 2 * expected;

/// Returns the position of the center of the middle run. The position [end] is after the last run.
double centerOfRuns(Int32List runs, {required int end}) {
  final middle = runs.length ~/ 2;
  var position = end.toDouble();
  for (var i = runs.length - 1; i > middle; i--) {
    position -= runs[i];
  }
  return position - runs[middle] / 2.0;
}

/// Adds [candidate] to [found], or merges it with the first equal pattern.
void mergePattern(List<Pattern> found, Pattern candidate) {
  final index = found.indexWhere((pattern) => pattern.equals(candidate));
  if (index == -1) {
    found.add(candidate);
  } else {
    found[index] = found[index].merge(candidate);
  }
}
