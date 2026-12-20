import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/known_modules.dart';

/// The number of times that the equalizer calculates the colors again. Usually, the colors do not change after some rounds.
const _rounds = 6;

/// The local average uses the modules up to this distance.
const _averageRadius = 4;

/// This makes the importance of a neighbor small if the values do not show its effect.
const _damping = 1e-3;

/// The pairs of neighbors with the same importance: the blur of a camera is the same on two opposite sides.
const _neighbors = [(x: 1, y: 0), (x: 0, y: 1), (x: 1, y: 1), (x: 1, y: -1)];

/// Finds the colors of the modules in an image that is not sharp, and writes them to `out`.
///
/// In such an image, the brightness of a module includes a part of the brightness of its neighbors. Thus a light module
/// between dark modules can be darker than a limit. The equalizer first uses a limit. From these colors, it calculates
/// the effect of the neighbors, removes it, and finds better colors. It does this again until the colors do not change.
///
/// The [brightness] has `size + 2` rows and columns, because it includes a light line on each side of the code.
Bitmap equalize(Float64List brightness, {required int size, Bitmap? out}) {
  final side = size + 2;
  final known = _knownSigns(size);
  final contrast = _contrastOf(brightness, known, side: side);
  var signs = _signsOf(contrast, known);
  for (var round = 0; round < _rounds; round++) {
    final next = _signsOf(_removeNeighbors(contrast, signs, side: side), known);
    if (_isEqual(next, signs)) break;
    signs = next;
  }
  return _toBitmap(signs, size: size, out: out);
}

/// Returns 1 for a known dark module, -1 for a known light module, and 0 for each other module.
Float64List _knownSigns(int size) {
  final (:x, :y, :colors, weights: _, totalWeight: _) = knownModulesOf(size);
  final signs = Float64List((size + 2) * (size + 2));
  for (var i = 0; i < x.length; i++) {
    signs[(y[i].floor() + 1) * (size + 2) + x[i].floor() + 1] = colors[i] == 1 ? 1 : -1;
  }
  return signs;
}

/// Returns the difference between each module and the modules around it. A dark module has a positive value, also in a
/// code with light modules on a dark background.
Float64List _contrastOf(Float64List brightness, Float64List known, {required int side}) {
  final contrast = _removeAverage(brightness, side: side);
  final direction = _product(contrast, known) > 0 ? 1 : -1;
  for (var i = 0; i < contrast.length; i++) {
    contrast[i] *= direction;
  }
  return contrast;
}

Float64List _signsOf(Float64List contrast, Float64List known) => .fromList([
  for (var i = 0; i < contrast.length; i++)
    if (known[i] != 0) known[i] else if (contrast[i] >= 0) 1 else -1,
]);

bool _isEqual(Float64List a, Float64List b) {
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Returns [contrast] without the effect of the neighbors, if the colors of the modules are [signs].
Float64List _removeNeighbors(Float64List contrast, Float64List signs, {required int side}) {
  final parts = [
    _removeAverage(signs, side: side),
    for (final (:x, :y) in _neighbors) _removeAverage(_addPair(signs, y * side + x, side: side), side: side),
  ];
  final weights = _fit(parts, contrast);
  final clean = Float64List(contrast.length);
  for (var i = 0; i < clean.length; i++) {
    // The average of the colors around the module is not a part of the contrast, so add it again.
    var value = contrast[i] + weights[0] * (signs[i] - parts[0][i]);
    for (var part = 1; part < parts.length; part++) {
      value -= weights[part] * parts[part][i];
    }
    clean[i] = value;
  }
  return clean;
}

/// Returns the sum of the modules [offset] before and after each module. The area around the code is light.
Float64List _addPair(Float64List signs, int offset, {required int side}) {
  final sums = Float64List(signs.length)..fillRange(0, signs.length, -2);
  for (var y = 1; y < side - 1; y++) {
    for (var i = y * side + 1; i < (y + 1) * side - 1; i++) {
      sums[i] = signs[i - offset] + signs[i + offset];
    }
  }
  return sums;
}

/// Returns the weight of each of the [parts] whose sum is nearest to [target]. This is a fit with the least squares.
List<double> _fit(List<Float64List> parts, Float64List target) => _solve([
  for (final (row, part) in parts.indexed)
    [
      for (final (column, other) in parts.indexed)
        _product(part, other) + (row == column ? _damping * target.length : 0),
      _product(part, target),
    ],
]);

/// Solves linear equations with the method of Gauss and Jordan. The last value of a row is its right side.
List<double> _solve(List<List<double>> rows) {
  for (var pivot = 0; pivot < rows.length; pivot++) {
    for (var row = 0; row < rows.length; row++) {
      if (row == pivot) continue;
      final factor = rows[row][pivot] / rows[pivot][pivot];
      for (var column = pivot; column <= rows.length; column++) {
        rows[row][column] -= factor * rows[pivot][column];
      }
    }
  }
  return [for (final (i, row) in rows.indexed) row.last / row[i]];
}

double _product(Float64List a, Float64List b) {
  var sum = 0.0;
  for (var i = 0; i < a.length; i++) {
    sum += a[i] * b[i];
  }
  return sum;
}

/// Returns the difference between each value and the average of the square around it.
Float64List _removeAverage(Float64List values, {required int side}) {
  final sums = _integrate(values, side: side);
  final width = side + 1;
  final result = Float64List(values.length);
  for (var y = 0; y < side; y++) {
    final top = math.max(0, y - _averageRadius);
    final bottom = math.min(side, y + _averageRadius + 1);
    for (var x = 0; x < side; x++) {
      final left = math.max(0, x - _averageRadius);
      final right = math.min(side, x + _averageRadius + 1);
      final sum =
          sums[bottom * width + right] -
          sums[top * width + right] -
          sums[bottom * width + left] +
          sums[top * width + left];
      result[y * side + x] = values[y * side + x] - sum / ((bottom - top) * (right - left));
    }
  }
  return result;
}

/// Returns the sum of the values above and to the left of each corner of a module.
Float64List _integrate(Float64List values, {required int side}) {
  final width = side + 1;
  final sums = Float64List(width * width);
  for (var y = 0; y < side; y++) {
    var row = 0.0;
    for (var x = 0; x < side; x++) {
      row += values[y * side + x];
      sums[(y + 1) * width + x + 1] = sums[y * width + x + 1] + row;
    }
  }
  return sums;
}

Bitmap _toBitmap(Float64List signs, {required int size, Bitmap? out}) {
  final code = (out ?? Bitmap(width: size, height: size))..reset(width: size, height: size);
  for (var y = 0; y < size; y++) {
    for (var x = 0; x < size; x++) {
      code.set(x: x, y: y, v: signs[(y + 1) * (size + 2) + x + 1] > 0);
    }
  }
  return code;
}
