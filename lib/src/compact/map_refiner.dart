import 'dart:typed_data';

import 'package:pure_qr/src/compact/gray_view.dart';
import 'package:pure_qr/src/compact/module_map.dart';

/// The number of times that the refiner measures all the edges.
const _rounds = 4;

/// The number of steps between the centers of two modules in which the refiner looks for the edge.
const _steps = 10;

/// The smallest difference between two modules with different colors, as a part of the average difference.
const _minPart = 0.6;

/// The largest distance between an edge and its correct position after the first rounds, in modules.
const _maxDistance = 0.3;

/// The number of values that describe a small change of a perspective.
const _values = 8;

/// Two modules that are next to each other: the center of the first one, and the distance to the second one.
typedef ModulePair = ({double x, double y, double dx, double dy});

/// The change of a map: a line of the equation for each edge, and then the distance of the edge.
typedef _Equation = Float64List;

/// Moves an almost correct map until the edges between the dark and the light modules of the [pairs] are correct.
///
/// Between the centers of two modules with different colors, the edge is in the middle. Its distance from the middle is
/// the error of the map in this direction. The refiner calculates the perspective with the smallest errors.
ModuleMap refineMap(ModuleMap start, GrayView gray, List<ModulePair> pairs) {
  var map = start;
  for (var round = 0; round < _rounds; round++) {
    final limit = round < _rounds ~/ 2 ? 0.5 : _maxDistance;
    final equations = _equationsOf(map, gray, pairs).where((equation) => equation.last.abs() <= limit).toList();
    final change = equations.length < 4 * _values ? null : _solve(equations);
    if (change == null) return map;
    map = ModuleMap(
      corners: [
        for (final (:x, :y) in map.modules)
          if (_changeAt(change, x, y) case (final dx, final dy)) map.pointAt(x + dx, y + dy),
      ],
      modules: map.modules,
    );
  }
  return map;
}

List<_Equation> _equationsOf(ModuleMap map, GrayView gray, List<ModulePair> pairs) {
  final differences = [
    for (final (:x, :y, :dx, :dy) in pairs) map.brightnessAt(gray, x + dx, y + dy) - map.brightnessAt(gray, x, y),
  ];
  final average = differences.fold(0.0, (sum, value) => sum + value.abs()) / differences.length;
  return [
    for (final (i, pair) in pairs.indexed)
      if (differences[i].abs() > _minPart * average)
        if (_edgeOf(map, gray, pair) case final distance?) _equationOf(pair, distance),
  ];
}

/// Returns the distance of the edge from the middle between two modules: from -0.5 to 0.5.
double? _edgeOf(ModuleMap map, GrayView gray, ModulePair pair) {
  final (:x, :y, :dx, :dy) = pair;
  final line = [for (var i = 0; i <= _steps; i++) map.brightnessAt(gray, x + dx * i / _steps, y + dy * i / _steps)];
  final middle = (line.first + line.last) / 2;
  for (var i = 1; i < line.length; i++) {
    if (line[i] < middle == line.first < middle) continue;
    return (i - 1 + (line[i - 1] - middle) / (line[i - 1] - line[i])) / _steps - 0.5;
  }
  return null;
}

_Equation _equationOf(ModulePair pair, double distance) {
  final (:x, :y, :dx, :dy) = pair;
  final (u, v) = (x + dx / 2, y + dy / 2);
  // The edge moves along the pair, and `length` changes the sum of the two parts to a part of the pair.
  final length = dx * dx + dy * dy;
  final (a, b) = (dx / length, dy / length);
  final scale = a * u + b * v;
  return .fromList([a, a * u, a * v, b, b * u, b * v, scale * u, scale * v, distance]);
}

/// Returns the change of the position ([x], [y]) for the values of [change].
(double, double) _changeAt(List<double> change, double x, double y) {
  final [a, b, c, d, e, f, g, h] = change;
  final scale = g * x + h * y;
  return (a + b * x + c * y + scale * x, d + e * x + f * y + scale * y);
}

/// Returns the values with the smallest sum of the squares of the errors, or `null` if the [equations] do not give them.
List<double>? _solve(List<_Equation> equations) {
  final rows = _productsOf(equations);
  for (var i = 0; i < _values; i++) {
    // The matrix is symmetric and positive, so the elimination does not have to change the order of the rows.
    final pivot = rows[i][i];
    if (pivot < 1e-6) return null;
    for (var k = 0; k <= _values; k++) {
      rows[i][k] /= pivot;
    }
    for (var other = 0; other < _values; other++) {
      final factor = other == i ? 0.0 : rows[other][i];
      if (factor == 0) continue;
      for (var k = 0; k <= _values; k++) {
        rows[other][k] -= factor * rows[i][k];
      }
    }
  }
  return [for (final row in rows) row.last];
}

/// Returns the sums of the products of each two values of the [equations].
List<Float64List> _productsOf(List<_Equation> equations) {
  final rows = [for (var i = 0; i < _values; i++) Float64List(_values + 1)];
  for (final line in equations) {
    for (var i = 0; i < _values; i++) {
      final (row, value) = (rows[i], line[i]);
      for (var k = 0; k <= _values; k++) {
        row[k] += value * line[k];
      }
    }
  }
  return rows;
}
