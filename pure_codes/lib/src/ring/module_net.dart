import 'dart:math' as math;

import 'package:pure_codes/src/core/image_point.dart';

/// The approximate distance between two nodes of a net, in modules.
const _nodeDistance = 7;

/// The steps from a node to the 8 nodes next to it, or from a position to the 8 positions around it.
const kDirections = [(1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)];

/// The distances that the parts of a code move, in modules. Between the nodes, the distance changes smoothly.
final class ModuleNet {
  /// Creates a net with no movement, for a code with [size] modules on a side.
  ModuleNet(int size) : this._(size, math.max(2, (size / _nodeDistance).round()));

  ModuleNet._(int size, this.cells) : spacing = size / cells, _shifts = List.filled((cells + 1) * (cells + 1), null);

  /// The number of cells on a side. The net has one more node on a side.
  final int cells;

  /// The distance between two nodes, in modules.
  final double spacing;
  final List<ImagePoint?> _shifts;

  ImagePoint _nodeAt(int column, int row) => _shifts[row * (cells + 1) + column] ?? (x: 0, y: 0);

  /// Returns the distance that the module at ([x], [y]) moves.
  ImagePoint shiftAt(int x, int y) {
    final (left, top) = ((x + 0.5) / spacing, (y + 0.5) / spacing);
    final (column, row) = (math.min(cells - 1, left.toInt()), math.min(cells - 1, top.toInt()));
    final (dx, dy) = (left - column, top - row);
    final (a, b) = (_nodeAt(column, row), _nodeAt(column + 1, row));
    final (c, d) = (_nodeAt(column, row + 1), _nodeAt(column + 1, row + 1));
    double mix(double Function(ImagePoint) read) =>
        (read(a) * (1 - dx) + read(b) * dx) * (1 - dy) + (read(c) * (1 - dx) + read(d) * dx) * dy;
    return (x: mix((node) => node.x), y: mix((node) => node.y));
  }

  /// Returns the average movement of the nodes next to a node. It ignores the nodes that have no movement yet.
  ImagePoint expectedAt(int column, int row) {
    final near = [
      for (final (dx, dy) in kDirections)
        if (_isInside(column + dx) && _isInside(row + dy)) _shifts[(row + dy) * (cells + 1) + column + dx],
    ].nonNulls;
    if (near.isEmpty) return (x: 0, y: 0);
    return (
      x: near.fold(0.0, (sum, shift) => sum + shift.x) / near.length,
      y: near.fold(0.0, (sum, shift) => sum + shift.y) / near.length,
    );
  }

  /// Moves the node at ([column], [row]) by [shift].
  void moveNode(int column, int row, ImagePoint shift) => _shifts[row * (cells + 1) + column] = shift;

  bool _isInside(int position) => position >= 0 && position <= cells;
}
