import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_codes/src/ring/linear_equations.dart';
import 'package:pure_codes/src/ring/ring_layout.dart';
import 'package:pure_codes/src/ring/soft_modules.dart';

/// The largest distance between a module and a neighbor that gives light to it, in modules.
const _reach = 2;

/// The number of different distances to a neighbor, from 0 to `2 * sqrt(2)`.
const _distances = 6;

/// The number of times that [equalize] uses the colors of all the modules to calculate the factors again.
const _rounds = 3;

/// The smallest certainty of a module whose color [equalize] uses.
const _minCertainty = 0.25;

/// The part of the light of the neighbors that [sharpen] removes.
const _strength = 0.5;

/// Returns [values] with more contrast between a module and its four neighbors.
///
/// Small damage changes this result less than the result of [equalize].
Float32List sharpen(Float32List values, {required int size}) {
  final out = Float32List(values.length);
  for (var i = 0; i < values.length; i++) {
    final (x, y) = (i % size, i ~/ size);
    final around =
        values[x > 0 ? i - 1 : i] +
        values[x < size - 1 ? i + 1 : i] +
        values[y > 0 ? i - size : i] +
        values[y < size - 1 ? i + size : i];
    out[i] = values[i] + _strength * (values[i] - around / 4);
  }
  return out;
}

/// Removes the light that each module gets from its neighbors in an image that is not sharp. The [values] are the
/// brightness of the modules, and [modules] are their colors.
///
/// The colors of the [header] and of the light ring are known. The first result has the factors that are the best for
/// these modules. The colors of the first result then give better factors for the next result, and so on.
Iterable<Float32List> equalize(Float32List values, SoftModules modules, {required Uint8List header}) sync* {
  final size = modules.size;
  final known = _knownColors(size, header);
  final inputs = [for (var i = 0; i < size * size; i++) _inputsOf(values, i % size, i ~/ size, size: size)];
  var colors = Float32List(size * size);
  for (final MapEntry(key: module, value: color) in known.entries) {
    colors[module] = color;
  }
  for (var round = 0; round <= _rounds; round++) {
    final equations = LinearEquations(_distances + 1);
    for (final (i, color) in colors.indexed) {
      if (color.abs() >= _minCertainty) equations.add(inputs[i], color.sign, known.containsKey(i) ? 2 : 1);
    }
    final factors = equations.solve();
    if (factors == null) return;
    colors = .fromList([for (final input in inputs) _multiply(input, factors)]);
    // `SoftModules` needs a brightness, and a dark module has a low brightness.
    yield .fromList([for (final color in colors) 128 - 100 * color * modules.sign]);
  }
}

/// Returns 1 (dark) or -1 (light) for each module whose color is known. The outer ring is not in the result, because the
/// area next to it can have any color.
Map<int, double> _knownColors(int size, Uint8List header) => {
  for (final (i, module) in headerModulesOf(size).indexed) module: header[i] * 2.0 - 1,
  for (var i = 1; i < size - 1; i++)
    for (final module in [size + i, (size - 2) * size + i, i * size + 1, i * size + size - 2]) module: -1,
};

/// Returns the sum of the brightness of the neighbors at each distance, and then 1 for the constant part.
Float64List _inputsOf(Float32List values, int x, int y, {required int size}) {
  final sums = Float64List(_distances + 1)..[_distances] = 1;
  for (var dy = -_reach; dy <= _reach; dy++) {
    final row = math.min(math.max(y + dy, 0), size - 1) * size;
    for (var dx = -_reach; dx <= _reach; dx++) {
      final column = math.min(math.max(x + dx, 0), size - 1);
      sums[_distanceIndex[dx.abs()][dy.abs()]] += values[row + column] / 255;
    }
  }
  return sums;
}

/// The index of the distance for the steps in the two directions.
const _distanceIndex = [
  [0, 1, 3],
  [1, 2, 4],
  [3, 4, 5],
];

double _multiply(Float64List inputs, List<double> factors) {
  var sum = 0.0;
  for (var i = 0; i < inputs.length; i++) {
    sum += inputs[i] * factors[i];
  }
  return sum;
}
