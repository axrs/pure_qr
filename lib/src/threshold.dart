import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_qr/src/block_grid.dart';
import 'package:pure_qr/src/block_measurer.dart';

/// The threshold of a block averages the blocks that are up to this number of blocks away.
const _radius = 2;
const _windowSide = 2 * _radius + 1;
const _windowArea = _windowSide * _windowSide;

/// Calculates the largest brightness of a dark pixel, for each block of an image.
///
/// The limits in this class come from experiments with photos. They are not a part of the QR standard.
final class Threshold {
  /// Creates the thresholds for the [_blocks] of [_grid].
  factory Threshold({required BlockGrid grid, required Uint32List blocks, required double colorSpread}) {
    final traits = _Traits.of(grid, blocks, colorSpread: colorSpread);
    return ._(
      grid: grid,
      blocks: blocks,
      traits: traits,
      sums: _integrate(grid, blocks),
      squares: traits.usesVariance ? _integrateSquares(grid, blocks) : null,
    );
  }

  Threshold._({
    required this._grid,
    required this._blocks,
    required this._traits,
    required this._sums,
    required this._squares,
  });

  /// The result of [cutOf] for a block with no dark pixels.
  static const int noDarkPixels = -1;

  final BlockGrid _grid;
  final Uint32List _blocks;
  final _Traits _traits;
  final Uint32List _sums;
  final Float32List? _squares;

  /// Returns the largest brightness of a dark pixel in the block at ([column], [row]), or [noDarkPixels].
  int cutOf({required int column, required int row}) {
    final block = Block(_blocks[row * _grid.columns + column]);
    final window = _Window.around(_grid, column: column, row: row);
    final average = window.sumOf(_sums) ~/ _windowArea;
    if (average < block.min) return noDarkPixels;
    if (average >= block.max) return 0xFF;

    final cut =
        average +
        _adjustToBlock(average, block) +
        _adjustToColor(_traits, average, block) +
        _adjustToVariance(average, block, squares: _squares, window: window) +
        _adjustToContrast(_traits, average, block) +
        _traits.spotBias;
    return math.max(block.min, math.min(block.max, cut));
  }
}

int _limit(int value, {required int min, required int max}) => math.max(min, math.min(max, value));

int _adjustToBlock(int average, Block block) => _limit((block.average - average) >> 4, min: 0, max: 1);

int _adjustToColor(_Traits traits, int average, Block block) {
  if (block.range <= 6 || average <= 48 || average >= 232) return 0;
  final boost = traits.colorSpread > 8 ? traits.colorSpread - 8 : 0;
  final middle = 128 - (average - 128).abs();
  return math.min(1, ((boost * (block.range - 6) * middle) / 2200000).toInt());
}

int _adjustToVariance(int average, Block block, {required Float32List? squares, required _Window window}) {
  if (squares == null || block.range < 6 || block.range > 128) return 0;
  final variance = math.max(0, window.sumOfSquares(squares) / _windowArea - average * average);
  final gap = average - block.min;
  return _limit((gap * (variance - 196) / ((variance + 832) * 9)).toInt(), min: -1, max: 4);
}

int _adjustToContrast(_Traits traits, int average, Block block) {
  final range = block.range;
  final isColored = traits.colorSpread > 10 && range >= 8 && range <= 96 && average > block.min + 8 && average < 192;
  final isFaint = traits.isMostlyFlat && range >= 6 && range <= 20 && average < 196;
  return (isColored ? 1 : 0) + (isFaint ? 1 : 0);
}

/// The properties of an image as a whole.
final class _Traits {
  const _Traits({required this.colorSpread, required this.flatShare, required this.contrastShare});

  factory _Traits.of(BlockGrid grid, Uint32List blocks, {required double colorSpread}) {
    var flat = 0;
    var contrast = 0;
    for (var i = 0; i < grid.length; i++) {
      final block = Block(blocks[i]);
      if (block.range <= 10) flat++;
      if (block.range > 40 && block.average < 224) contrast++;
    }
    return _Traits(colorSpread: colorSpread, flatShare: flat / grid.length, contrastShare: contrast / grid.length);
  }

  /// The result of `measureColorSpread`.
  final double colorSpread;

  /// The part of the blocks that has almost one brightness.
  final double flatShare;

  /// The part of the blocks that has light and dark pixels.
  final double contrastShare;

  bool get usesVariance => flatShare < 0.62 || colorSpread > 30;

  bool get isMostlyFlat => flatShare > 0.68 && flatShare < 0.86;

  /// The correction for an image with a little color and almost no contrast.
  int get spotBias {
    final isFlat = flatShare > 0.55 && flatShare < 0.66 && contrastShare < 0.02;
    return isFlat && colorSpread > 10 && colorSpread < 20 ? -1 : 0;
  }
}

/// The positions, in an integral image, of the corners of the window around a block.
final class _Window {
  const _Window({required this.top, required this.bottom, required this.left, required this.right});

  factory _Window.around(BlockGrid grid, {required int column, required int row}) {
    final stride = grid.columns + 1;
    final top = _limit(row - _radius, min: 0, max: grid.rows - _windowSide);
    final left = _limit(column - _radius, min: 0, max: grid.columns - _windowSide);
    return _Window(top: top * stride, bottom: (top + _windowSide) * stride, left: left, right: left + _windowSide);
  }

  final int top;
  final int bottom;
  final int left;
  final int right;

  int sumOf(Uint32List table) => table[bottom + right] - table[top + right] - table[bottom + left] + table[top + left];

  double sumOfSquares(Float32List table) =>
      table[bottom + right] - table[top + right] - table[bottom + left] + table[top + left];
}

/// Returns the integral image of the averages: the sum of all the blocks above and to the left of each position.
Uint32List _integrate(BlockGrid grid, Uint32List blocks) {
  final stride = grid.columns + 1;
  final table = Uint32List(stride * (grid.rows + 1));
  for (var row = 0, index = 0; row < grid.rows; row++) {
    var sum = 0;
    for (var position = (row + 1) * stride + 1; position < (row + 2) * stride; position++, index++) {
      sum += Block(blocks[index]).average;
      table[position] = table[position - stride] + sum;
    }
  }
  return table;
}

/// Does the same as [_integrate] for the squares of the averages.
Float32List _integrateSquares(BlockGrid grid, Uint32List blocks) {
  final stride = grid.columns + 1;
  final table = Float32List(stride * (grid.rows + 1));
  for (var row = 0, index = 0; row < grid.rows; row++) {
    var sum = 0.0;
    for (var position = (row + 1) * stride + 1; position < (row + 2) * stride; position++, index++) {
      final average = Block(blocks[index]).average;
      sum += average * average;
      table[position] = table[position - stride] + sum;
    }
  }
  return table;
}
