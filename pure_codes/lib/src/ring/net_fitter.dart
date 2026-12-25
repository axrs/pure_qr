import 'dart:math' as math;

import 'package:pure_codes/src/core/image_point.dart';
import 'package:pure_codes/src/ring/gray_view.dart';
import 'package:pure_codes/src/ring/module_net.dart';
import 'package:pure_codes/src/ring/module_positions.dart';
import 'package:pure_codes/src/ring/soft_modules.dart';

/// The distances of the steps of a node, in modules.
const _steps = [0.4, 0.2, 0.1];

/// The number of modules on each side of a node that show if the node is at the correct position.
const _reach = 4;

/// The part of the clarity that a node loses for each module of distance from the position that its neighbors expect.
const _tension = 0.15;

/// The importance of a module of the rings. Its color is known, and the color of the other modules is not.
const _ringWeight = 2.0;

/// Moves the nodes of a net until the modules around them are as clear as possible.
///
/// If a position is on the line between two modules, its brightness is between dark and light. Thus the data shows if
/// the grid is correct, and the code needs no alignment patterns. The function starts at the rings, whose colors it
/// knows, and goes to the middle.
ModuleNet fitNet(ModulePositions positions, GrayView gray, SoftModules modules) {
  final net = ModuleNet(positions.size);
  final fitter = _Fitter(positions, gray, modules);
  final nodes = [
    for (var row = 0; row <= net.cells; row++)
      for (var column = 0; column <= net.cells; column++) (column, row),
  ];
  int depthOf((int, int) node) => [node.$1, node.$2, net.cells - node.$1, net.cells - node.$2].reduce(math.min);
  nodes.sort((a, b) => depthOf(a).compareTo(depthOf(b)));
  for (final (column, row) in nodes.followedBy(nodes)) {
    final center = (x: column * net.spacing, y: row * net.spacing);
    net.moveNode(column, row, fitter.fit(center, expected: net.expectedAt(column, row)));
  }
  return net;
}

final class _Fitter {
  _Fitter(this._positions, this._gray, this._modules);

  final ModulePositions _positions;
  final GrayView _gray;
  final SoftModules _modules;

  /// Returns the best movement for the modules around [center]. It starts at the [expected] movement.
  ImagePoint fit(ImagePoint center, {required ImagePoint expected}) {
    double scoreOf(ImagePoint shift) => _clarityAt(center, shift) - _tension * distanceBetween(shift, expected);
    var best = expected;
    var bestScore = scoreOf(best);
    for (final step in _steps) {
      for (var isBetter = true; isBetter;) {
        isBetter = false;
        final start = best;
        for (final (dx, dy) in kDirections) {
          final shift = (x: start.x + dx * step, y: start.y + dy * step);
          final score = scoreOf(shift);
          if (score <= bestScore) continue;
          (best, bestScore, isBetter) = (shift, score, true);
        }
      }
    }
    return best;
  }

  /// Returns the average clarity of the modules around [center], after they move by [shift].
  double _clarityAt(ImagePoint center, ImagePoint shift) {
    final size = _positions.size;
    var (sum, weights) = (0.0, 0.0);
    for (var y = math.max(0, center.y.round() - _reach); y < math.min(size, center.y.round() + _reach); y++) {
      for (var x = math.max(0, center.x.round() - _reach); x < math.min(size, center.x.round() + _reach); x++) {
        final brightness = _positions.brightnessAt(_gray, x, y, dx: shift.x, dy: shift.y);
        final color = _modules.colorOf(y * size + x, brightness).clamp(-1.0, 1.0);
        final depth = [x, y, size - 1 - x, size - 1 - y].reduce(math.min);
        if (depth < 2) {
          sum += _ringWeight * (depth == 0 ? color : -color);
          weights += _ringWeight;
        } else {
          sum += color.abs();
          weights++;
        }
      }
    }
    return sum / weights;
  }
}
