import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_qr/src/block_grid.dart';
import 'package:pure_qr/src/block_measurer.dart';

/// The limits for the smallest range of brightness in a block with a part of a code.
///
/// In the test photos, the finder patterns of each code that only the enlarged image shows have a range of 51 or more.
/// The other parts of a code that is not sharp have a smaller range.
const kMinContrast = 16;
const _maxLimit = 24;

/// The smallest difference between the range of the noise and the range of a block with contrast.
const _noiseMargin = 6;

/// Shows the parts of an image that can have a code with very small modules.
///
/// Such a code has light and dark pixels in almost each block. The other blocks have one color and some noise.
final class ContrastMap {
  ContrastMap._(this._grid, this._blocks, this._distances);

  /// Reads the [blocks] of [grid], which `measureBlocks` measured.
  factory ContrastMap.of(BlockGrid grid, Uint32List blocks) {
    final limit = (_noiseOf(grid, blocks) + _noiseMargin).clamp(kMinContrast, _maxLimit);
    final distances = Uint8List(grid.length)..fillRange(0, grid.length, _far);
    for (var index = 0; index < grid.length; index++) {
      if (Block(blocks[index]).range >= limit) _mark(grid, distances, index);
    }
    return ._(grid, blocks, distances);
  }

  static const _far = 3;

  final BlockGrid _grid;
  final Uint32List _blocks;

  /// The distance of each block from the nearest block with contrast: 0, 1, 2 or [_far].
  final Uint8List _distances;

  /// `true` if no block has contrast.
  late final bool isFlat = _distances.every((distance) => distance == _far);

  /// Returns the measurements of the block at ([column], [row]).
  Block blockAt({required int column, required int row}) => Block(_blocks[row * _grid.columns + column]);

  /// Returns `true` if the block at ([column], [row]) has contrast, or if a block next to it has contrast.
  bool canHaveCode({required int column, required int row}) => _distances[row * _grid.columns + column] <= 1;

  /// Returns `true` if the threshold of a block with [canHaveCode] uses the block at ([column], [row]).
  bool isNearCode({required int column, required int row}) => _distances[row * _grid.columns + column] < _far;

  /// Returns the range of brightness that a quarter of the blocks do not have. In most images, it is the noise.
  static int _noiseOf(BlockGrid grid, Uint32List blocks) {
    final counts = Uint32List(256);
    for (var index = 0; index < grid.length; index++) {
      counts[Block(blocks[index]).range]++;
    }
    var range = 0;
    for (var count = counts[0]; 4 * count < grid.length; count += counts[range]) {
      range++;
    }
    return range;
  }

  static void _mark(BlockGrid grid, Uint8List distances, int index) {
    final column = index % grid.columns;
    final row = index ~/ grid.columns;
    for (var y = math.max(0, row - 2); y <= math.min(grid.rows - 1, row + 2); y++) {
      for (var x = math.max(0, column - 2); x <= math.min(grid.columns - 1, column + 2); x++) {
        final distance = math.max((x - column).abs(), (y - row).abs());
        final position = y * grid.columns + x;
        if (distance < distances[position]) distances[position] = distance;
      }
    }
  }
}
