import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_qr/src/bent_grid.dart';
import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/equalizer.dart';
import 'package:pure_qr/src/image.dart';
import 'package:pure_qr/src/image_point.dart';
import 'package:pure_qr/src/known_modules.dart';

/// The index of the bottom right point of a grid.
const _corner = 2;

/// The values of the shape that move the corner, and the values that also bend the grid.
const _cornerValues = [4, 5];
const _bendValues = [4, 5, 8, 9, 10, 11, 12, 13, 14, 15];

/// The part of the known modules that can be wrong before the fine steps.
const _maxFirstErrors = 0.32;

/// The number of errors that a correct grid can have above [_maxFirstErrors] in the first modules.
const _errorMargin = 10;

/// The distance from the center of a module to the four positions that must have the same color, in modules.
const _probeOffset = 0.3;

/// The importance of a known module when the fitter uses all the modules.
const _knownFactor = 2;

/// The cost of a module that is not in the image.
const _outsideCost = 8;

/// A cost that is larger than the cost of each grid.
const _maxCost = 1 << 30;

/// The largest number of times that the fitter uses one length of a step.
const _maxRounds = 4;

/// Returns the cost of a grid. The function can stop and return any larger value when the cost is more than `limit`.
typedef _Cost = int Function(BentGrid grid, int limit);

/// Moves and bends a grid until the image agrees with it.
///
/// The fitter does not know the text of the code. It uses two facts: some modules have the same color in each code, and
/// all the positions in one module have the same color.
final class GridFitter {
  /// Creates a fitter that starts with the grid [_base].
  GridFitter(this._bitmap, this._base) : _known = knownModulesOf(_base.size), _shape = Float64List(kShapeLength);

  final Bitmap _bitmap;
  final GridBase _base;
  final KnownModules _known;

  /// The changes of [_base], in modules. Each step of the fitter writes to it.
  final Float64List _shape;

  /// The part of the known modules with the correct color, from 0 to 1.
  double get share => 1 - _knownErrors(_grid, _known.totalWeight) / _known.totalWeight;

  /// The part of the modules at the center of the three finder patterns with the correct color, from 0 to 1.
  ///
  /// The position of the corner does not change these modules. Thus use this value before [placeCorner], to see
  /// quickly that a trio is not a code.
  double get finderShare {
    final (:x, :y, :colors, weights: _, :totalWeight) = finderCoresOf(_base.size);
    final grid = _grid;
    var correct = 0;
    for (var i = 0; i < x.length; i++) {
      if (grid.colorAt(_bitmap, x[i], y[i]) == colors[i]) correct++;
    }
    return correct / totalWeight;
  }

  /// The four points of the grid in the image.
  List<ImagePoint> get points => [
    for (final (i, point) in _base.points.indexed)
      (x: point.x + _shape[2 * i] * _base.moduleSize, y: point.y + _shape[2 * i + 1] * _base.moduleSize),
  ];

  BentGrid get _grid => .new(_base, _shape);

  /// Reads the modules at the positions of the grid, and writes them to [out].
  Bitmap sample({Bitmap? out}) => _grid.sample(_bitmap, out: out);

  /// Reads the modules from [gray], and writes them to [out]. A pixel of the bitmap is [scale] pixels of the image.
  ///
  /// This is slower than [sample], but it can read modules that are not sharp.
  Bitmap sampleGray(QrImage gray, {required double scale, Bitmap? out}) => equalize(
    _grid.brightnessOf(gray, scale: scale),
    size: _base.size,
    out: out,
  );

  /// Searches the position of the finder pattern [index], which is only a guess. The corner moves with it.
  void placePattern(int index) {
    // The four points are a parallelogram, so the corner is opposite to the top left pattern.
    final direction = index == 0 ? -1 : 1;
    _search(math.max(3, _base.size ~/ 7), (x, y) {
      _movePoint(index, x, y);
      _movePoint(_corner, direction * x, direction * y);
    });
  }

  /// Searches the position of the bottom right corner.
  void placeCorner() {
    final (x, y) = (_shape[2 * _corner], _shape[2 * _corner + 1]);
    final isFound = _search(math.max(4, _base.size ~/ 5), (dx, dy) => _movePoint(_corner, x + dx, y + dy));
    if (isFound) _descend(_knownErrors, steps: const [0.5, 0.25], values: _cornerValues);
  }

  /// Bends the grid until the known modules have the correct colors.
  void fitKnown() => _descend(_knownErrors, steps: const [1, 0.5, 0.25]);

  /// Bends the grid until each module has one color.
  void fitAll() => _descend(_allErrors, steps: const [1, 0.5, 0.25, 0.12]);

  void _movePoint(int index, double x, double y) {
    _shape[2 * index] = x;
    _shape[2 * index + 1] = y;
  }

  /// Uses [move] for each position up to [radius] modules away, and keeps the best one. The nearest wins a tie.
  ///
  /// Returns `false` if the grid is wrong at each position.
  bool _search(int radius, void Function(double x, double y) move) {
    final first = (_known.totalWeight * _maxFirstErrors).toInt();
    var fewest = first;
    var best = (x: 0, y: 0);
    for (final offset in _offsetsOf(radius)) {
      move(offset.x.toDouble(), offset.y.toDouble());
      final errors = _knownErrors(_grid, fewest);
      if (errors >= fewest) continue;
      fewest = errors;
      best = offset;
    }
    move(best.x.toDouble(), best.y.toDouble());
    return fewest < first;
  }

  /// Changes the [values] of the shape one at a time, and keeps each change that decreases the cost.
  void _descend(_Cost costOf, {required List<double> steps, List<int> values = _bendValues}) {
    var lowest = costOf(_grid, _maxCost);
    for (final step in steps) {
      for (var round = 0; round < _maxRounds; round++) {
        final before = lowest;
        for (final index in values) {
          lowest = _tryStep(costOf, index: index, step: step, lowest: lowest);
        }
        if (lowest == before) break;
      }
    }
  }

  /// Returns the cost after a step in the better direction. If no step is better, does not change the shape.
  int _tryStep(_Cost costOf, {required int index, required double step, required int lowest}) {
    final start = _shape[index];
    for (final change in [step, -step]) {
      _shape[index] = start + change;
      final cost = costOf(_grid, lowest);
      if (cost < lowest) return cost;
    }
    _shape[index] = start;
    return lowest;
  }

  /// Returns the weight of the known modules with an incorrect color.
  ///
  /// Returns the weight of all the modules if the grid is clearly wrong. Usually, that needs only some of the modules.
  int _knownErrors(BentGrid grid, int limit) {
    final (:x, :y, :colors, :weights, :totalWeight) = _known;
    var errors = 0;
    var allowed = _errorMargin.toDouble();
    for (var i = 0; i < x.length && errors <= limit; i++) {
      allowed += weights[i] * _maxFirstErrors;
      if (grid.colorAt(_bitmap, x[i], y[i]) != colors[i]) errors += weights[i];
      if (errors > allowed) return totalWeight;
    }
    return errors;
  }

  /// Returns the number of positions that do not have the color of the center of their module, and the known errors.
  int _allErrors(BentGrid grid, int limit) {
    var errors = _knownFactor * _knownErrors(grid, limit);
    for (var row = 0; row < _base.size && errors <= limit; row++) {
      for (var column = 0; column < _base.size; column++) {
        errors += _moduleErrors(grid, column + 0.5, row + 0.5);
      }
    }
    return errors;
  }

  @pragma('vm:prefer-inline')
  int _moduleErrors(BentGrid grid, double u, double v) {
    final color = grid.colorAt(_bitmap, u, v);
    if (color == kNoColor) return _outsideCost;
    return (grid.colorAt(_bitmap, u - _probeOffset, v) == color ? 0 : 1) +
        (grid.colorAt(_bitmap, u + _probeOffset, v) == color ? 0 : 1) +
        (grid.colorAt(_bitmap, u, v - _probeOffset) == color ? 0 : 1) +
        (grid.colorAt(_bitmap, u, v + _probeOffset) == color ? 0 : 1);
  }
}

/// The positions for each radius that a fitter used.
final Map<int, List<({int x, int y})>> _offsets = {};

/// Returns the positions of a square around zero. The nearest positions come first.
List<({int x, int y})> _offsetsOf(int radius) => _offsets[radius] ??= [
  for (var y = -radius; y <= radius; y++)
    for (var x = -radius; x <= radius; x++) (x: x, y: y),
]..sort((a, b) => (a.x * a.x + a.y * a.y).compareTo(b.x * b.x + b.y * b.y));
