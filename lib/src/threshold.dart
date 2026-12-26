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
    final stride = _grid.columns + 1;
    final window =
        _limit(row - _radius, min: 0, max: _grid.rows - _windowSide) * stride +
        _limit(column - _radius, min: 0, max: _grid.columns - _windowSide);
    final below = window + _windowSide * stride;
    final sum = _sums[below + _windowSide] - _sums[window + _windowSide] - _sums[below] + _sums[window];
    final average = sum ~/ _windowArea;
    if (average < block.min) return noDarkPixels;
    if (average >= block.max) return 0xFF;

    final cut =
        average +
        _adjustToBlock(average, block) +
        _adjustToColor(_traits, average, block) +
        _adjustToVariance(average, block, window: window, below: below) +
        _adjustToContrast(_traits, average, block) +
        _traits.spotBias;
    return _limit(cut, min: block.min, max: block.max);
  }

  /// Uses the sum of the squares in the window, from its corners in the integral image, if the image needs it.
  int _adjustToVariance(int average, Block block, {required int window, required int below}) {
    final squares = _squares;
    if (squares == null || block.range < 6 || block.range > 128) return 0;
    final sum = squares[below + _windowSide] - squares[window + _windowSide] - squares[below] + squares[window];
    // This is much faster than `math.max`, which is slow for an `int` and a `double`.
    final difference = sum / _windowArea - average * average;
    final variance = difference > 0 ? difference : 0.0;
    final gap = average - block.min;
    return _limit((gap * (variance - 196) / ((variance + 832) * 9)).toInt(), min: -1, max: 4);
  }
}

@pragma('vm:prefer-inline')
int _limit(int value, {required int min, required int max}) => value < min ? min : (value > max ? max : value);

// A right shift of a negative difference gives a large positive number on the web, so this uses a comparison.
int _adjustToBlock(int average, Block block) => block.average - average >= 16 ? 1 : 0;

int _adjustToColor(_Traits traits, int average, Block block) {
  if (traits.colorSpread <= 8 || block.range <= 6 || average <= 48 || average >= 232) return 0;
  final boost = traits.colorSpread - 8;
  final middle = 128 - (average - 128).abs();
  return math.min(1, ((boost * (block.range - 6) * middle) / 2200000).toInt());
}

int _adjustToContrast(_Traits traits, int average, Block block) {
  final range = block.range;
  final isColored = traits.colorSpread > 10 && range >= 8 && range <= 96 && average > block.min + 8 && average < 192;
  final isFaint = traits.isMostlyFlat && range >= 6 && range <= 20 && average < 196;
  return (isColored ? 1 : 0) + (isFaint ? 1 : 0);
}

/// The properties of an image as a whole.
final class _Traits {
  _Traits({required this.colorSpread, required this.flatShare, required this.contrastShare});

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

  late final bool isMostlyFlat = flatShare > 0.68 && flatShare < 0.86;

  /// The correction for an image with a little color and almost no contrast.
  late final int spotBias = _spotBias();

  int _spotBias() {
    final isFlat = flatShare > 0.55 && flatShare < 0.66 && contrastShare < 0.02;
    return isFlat && colorSpread > 10 && colorSpread < 20 ? -1 : 0;
  }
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
