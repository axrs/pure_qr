import 'dart:typed_data';

import 'package:pure_codes/src/ring/gray_view.dart';
import 'package:pure_codes/src/ring/module_grid.dart';
import 'package:pure_codes/src/ring/module_net.dart';

/// The distance from the center of a module to the other positions that [ModulePositions.read] reads, in modules.
const _spread = 0.22;

/// The smallest side of a module for more than one position, in pixels. A small module has only one clear position.
const _minSideForSpread = 2.5;

/// The position in the image of each module of a code.
///
/// It is slow to calculate a position from the curves of a frame. Near the center of a module, this class uses the
/// distance to the next module instead.
final class ModulePositions {
  /// Calculates the positions of the modules of [grid].
  factory ModulePositions.of(ModuleGrid grid) {
    final size = grid.size;
    final positions = ModulePositions._(size, grid.moduleSide >= _minSideForSpread ? _spread : 0);
    for (var y = 0, i = 0; y <= size; y++) {
      for (var x = 0; x <= size; x++, i++) {
        final point = grid.pointAt(x + 0.5, y + 0.5);
        positions._x[i] = point.x;
        positions._y[i] = point.y;
      }
    }
    return positions;
  }

  ModulePositions._(this.size, this._reach)
    : _x = Float64List((size + 1) * (size + 1)),
      _y = Float64List((size + 1) * (size + 1));

  /// The number of modules on a side.
  final int size;

  final double _reach;

  /// The centers of the modules, row by row, with one more column and one more row.
  final Float64List _x;
  final Float64List _y;

  /// Returns the brightness at the module ([x], [y]), at a distance of ([dx], [dy]) modules from its center.
  double brightnessAt(GrayView gray, int x, int y, {required double dx, required double dy}) {
    final i = y * (size + 1) + x;
    final below = i + size + 1;
    return gray.at(
      _x[i] + (_x[i + 1] - _x[i]) * dx + (_x[below] - _x[i]) * dy,
      _y[i] + (_y[i + 1] - _y[i]) * dx + (_y[below] - _y[i]) * dy,
    );
  }

  /// Returns the brightness of each module, row by row. If [net] is not `null`, it moves the modules.
  Float32List read(GrayView gray, {ModuleNet? net}) {
    final values = Float32List(size * size);
    for (var y = 0, i = 0; y < size; y++) {
      for (var x = 0; x < size; x++, i++) {
        final (x: dx, y: dy) = net?.shiftAt(x, y) ?? (x: 0.0, y: 0.0);
        values[i] = _average(gray, x, y, dx: dx, dy: dy);
      }
    }
    return values;
  }

  /// Returns the average brightness of five positions in a module, or the brightness of one position.
  double _average(GrayView gray, int x, int y, {required double dx, required double dy}) {
    final center = brightnessAt(gray, x, y, dx: dx, dy: dy);
    if (_reach == 0) return center;
    return (center +
            brightnessAt(gray, x, y, dx: dx + _reach, dy: dy) +
            brightnessAt(gray, x, y, dx: dx - _reach, dy: dy) +
            brightnessAt(gray, x, y, dx: dx, dy: dy + _reach) +
            brightnessAt(gray, x, y, dx: dx, dy: dy - _reach)) /
        5;
  }
}
