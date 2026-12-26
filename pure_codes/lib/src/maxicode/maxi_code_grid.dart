import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_codes/src/core/gray_view.dart';
import 'package:pure_codes/src/core/map_fitter.dart';
import 'package:pure_codes/src/core/map_refiner.dart';
import 'package:pure_codes/src/core/module_map.dart';
import 'package:pure_codes/src/maxicode/maxi_code_geometry.dart';
import 'package:pure_codes/src/maxicode/maxi_code_layout.dart';
import 'package:pure_codes/src/maxicode/ring_finder.dart';

/// The number of turns of the code that the reader compares.
const _turns = 180;

/// The largest number of turns that the reader tries to read.
const _maxTries = 3;

/// The smallest contrast of the modules around the rings that shows a code, from 0 to 1.
const _minClarity = 0.35;

/// The smallest clarity of a turn in comparison with that of the best turn.
const _minPart = 0.7;

/// The distances from the middle, in modules, in which the fitter moves the grid one after the other.
const _reaches = [7.0, 8.5, 10.0, 12.0, 14.0, 16.0];

/// The distance around a module in which the reader looks for dark and light modules, in columns and in rows.
const _neighbors = 4;

/// A module: its center in columns and rows, and its value in [kMaxiBits].
typedef _Module = ({int row, int column, double x, int bit});

final List<_Module> _modules = [
  for (final (i, bit) in kMaxiBits.indexed)
    if (bit != kMaxiNone)
      if ((i ~/ kMaxiColumns, i % kMaxiColumns) case (final row, final column))
        (row: row, column: column, x: maxiColumnOf(row, column), bit: bit),
];

/// The modules around the rings that show the turn of the code.
final List<_Module> _marks = [
  for (final module in _modules)
    if (module.bit < 0 && module.row > 0) module,
];

/// Returns the grids that agree the best with the modules around the rings of [shape].
///
/// In a grid, the horizontal unit is the distance between two modules, and the vertical unit is a row.
Iterable<ModuleMap> gridsOf(RingShape shape, GrayView gray) sync* {
  final scores = [for (var i = 0; i < _turns; i++) _clarityOf(shape, gray, turn: 2 * math.pi * i / _turns)];
  final best = scores.reduce(math.max);
  final order = [
    for (var i = 0; i < _turns; i++)
      if (scores[i] >= math.max(_minClarity, _minPart * best) &&
          scores[i] >= scores[(i + 1) % _turns] &&
          scores[i] > scores[i - 1 < 0 ? _turns - 1 : i - 1])
        i,
  ]..sort((a, b) => scores[b].compareTo(scores[a]));
  for (final i in order.take(_maxTries)) {
    yield _fit(shape, gray, turn: 2 * math.pi * i / _turns);
  }
}

/// Returns how well the dark and the light marks agree with the image: 1 if all of them are correct, and 0 for noise.
double _clarityOf(RingShape shape, GrayView gray, {required double turn}) {
  final values = [
    for (final mark in _marks)
      if (shape.pointAt(mark.x - kMaxiMiddleColumn, (mark.row - kMaxiMiddleRow) * kMaxiRowPitch, turn: turn) case (
        :final x,
        :final y,
      ))
        gray.at(x, y),
  ];
  final range = values.reduce(math.max) - values.reduce(math.min);
  if (range < 12) return 0;
  double averageOf(int bit) {
    final own = [
      for (final (i, mark) in _marks.indexed)
        if (mark.bit == bit) values[i],
    ];
    return own.reduce((a, b) => a + b) / own.length;
  }

  return (averageOf(kMaxiLight) - averageOf(kMaxiDark)) / range;
}

ModuleMap _fit(RingShape shape, GrayView gray, {required double turn}) {
  var map = _around(_reaches.first, (x, y) {
    return shape.pointAt(x - kMaxiMiddleColumn, (y - kMaxiMiddleRow) * kMaxiRowPitch, turn: turn);
  });
  for (final reach in _reaches) {
    final wide = _around(reach, map.pointAt);
    map = fitMap(wide, gray, _pairsIn(reach));
  }
  return refineMap(map, gray, _pairs);
}

/// Returns the map with its four points at the distance [reach] from the middle. The points are not outside the code.
ModuleMap _around(double reach, ({double x, double y}) Function(double x, double y) pointAt) {
  final rows = math.min(reach / kMaxiRowPitch, kMaxiMiddleRow.toDouble());
  final modules = [
    for (final (x, y) in const [(-1, -1), (1, -1), (1, 1), (-1, 1)])
      (x: kMaxiMiddleColumn + x * math.min(reach, 14), y: kMaxiMiddleRow + y * rows),
  ];
  return ModuleMap(corners: [for (final (:x, :y) in modules) pointAt(x, y)], modules: modules);
}

/// The distances to three of the 6 modules around a module, in columns and in rows. The other three are the opposite ones.
const _sides = [(1.0, 0), (0.5, 1), (-0.5, 1)];

final Map<(double, int), _Module> _modulesAt = {
  for (final module in _modules) (module.x, module.row): module,
};

/// The number of pairs that is sufficient for one step of the fitter. More pairs only need more time.
const _enoughPairs = 350;

/// The pairs of modules that are next to each other, with the positions of their centers.
final List<ModulePair> _pairs = [
  for (final (row: row, column: _, :x, :bit) in _modules)
    for (final (dx, dy) in _sides)
      if (_modulesAt[(x + dx, row + dy)] case final next?)
        (x: x, y: row.toDouble(), dx: dx, dy: dy.toDouble(), sign: signOfColors(_colorOf(bit), _colorOf(next.bit))),
];

/// Returns some of the pairs of modules that are near the middle.
List<ModulePair> _pairsIn(double reach) {
  final near = [
    for (final pair in _pairs)
      if ((pair.x - kMaxiMiddleColumn).abs() <= reach)
        if ((pair.y - kMaxiMiddleRow).abs() * kMaxiRowPitch <= reach) pair,
  ];
  // Each module has 3 pairs, so a step of 3 or 6 gives only one side.
  final step = const [1, 2, 4, 5, 7].lastWhere((step) => step == 1 || near.length ~/ step >= _enoughPairs);
  return [for (var i = 0; i < near.length; i += step) near[i]];
}

bool? _colorOf(int bit) => switch (bit) {
  kMaxiDark => true,
  kMaxiLight => false,
  _ => null,
};

/// The brightness of the modules of a code, with an empty area around the code.
final class MaxiModules {
  /// Reads the modules on the grid [map].
  factory MaxiModules.of(ModuleMap map, GrayView gray) {
    final values = Float64List(_width * _height)..fillRange(0, _width * _height, double.nan);
    for (final (:row, :column, :x, bit: _) in _modules) {
      values[_indexOf(row, column)] = map.averageAt(gray, x, row.toDouble());
    }
    return ._(values);
  }

  const MaxiModules._(this._values);

  static const int _width = kMaxiColumns + 2 * _neighbors;
  static const int _height = kMaxiRows + 2 * _neighbors;

  /// The rows one after the other. A position with no module is not a number.
  final Float64List _values;

  static int _indexOf(int row, int column) => (row + _neighbors) * _width + column + _neighbors;

  /// Returns the 144 words of the code. The [sharpness] removes blur: it is 0 for no change.
  List<int> wordsWith({required double sharpness}) {
    final values = sharpness == 0 ? this : _sharpened(sharpness);
    final words = List.filled(144, 0);
    for (final (:row, :column, x: _, :bit) in _modules) {
      if (bit >= 0 && values._isDark(_indexOf(row, column))) words[bit ~/ 6] |= 32 >> bit % 6;
    }
    return words;
  }

  /// Returns the brightness with a larger difference between each module and the 6 modules around it.
  MaxiModules _sharpened(double sharpness) {
    final sharp = Float64List.fromList(_values);
    for (final (:row, :column, x: _, bit: _) in _modules) {
      final index = _indexOf(row, column);
      sharp[index] += sharpness * (_values[index] - _averageAround(index, isOddRow: row.isOdd));
    }
    return ._(sharp);
  }

  /// The rows with an odd number start half a module later, so their neighbors have other columns.
  double _averageAround(int index, {required bool isOddRow}) {
    final side = isOddRow ? 1 : -1;
    var (sum, count) = (0.0, 0);
    for (final step in [-1, 1, -_width, side - _width, _width, side + _width]) {
      final value = _values[index + step];
      if (value.isNaN) continue;
      sum += value;
      count++;
    }
    return sum / count;
  }

  /// Compares a module with the modules near it. The light can be different in the parts of the code.
  bool _isDark(int index) {
    var (min, max) = (double.infinity, double.negativeInfinity);
    for (var row = -_neighbors; row <= _neighbors; row++) {
      final middle = index + row * _width;
      for (var i = middle - _neighbors; i <= middle + _neighbors; i++) {
        final value = _values[i];
        // These are false for a position with no module.
        if (value < min) min = value;
        if (value > max) max = value;
      }
    }
    return _values[index] < (min + max) / 2;
  }
}
