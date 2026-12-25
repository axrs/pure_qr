import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_codes/src/core/block_grid.dart';

/// The largest drop for the sensitivities that also find noise.
const _smallDrop = 10;

/// How small a difference in brightness can be between light and dark pixels.
enum Sensitivity {
  /// For most images.
  normal(minContrast: 24, maxDrop: 0xFF),

  /// For images that are sharper than the source. They have more contrast, and also more noise.
  medium(minContrast: 16, maxDrop: _smallDrop),

  /// For dark images and pale codes. It also finds noise.
  high(minContrast: 5, maxDrop: _smallDrop);

  const Sensitivity({required this.minContrast, required this.maxDrop});

  /// A block with a smaller range of brightness than this has only light pixels or only dark pixels.
  final int minContrast;

  /// The largest difference between a light block and the brightness that a dark pixel near it must have.
  final int maxDrop;
}

// The sum, the minimum and the maximum of each pair of bytes. With these tables, a block needs 32 reads, and not 64.
final Uint16List _pairSums = .fromList([for (var i = 0; i < 0x10000; i++) (i & 0xFF) + (i >> 8)]);
final Uint8List _pairMins = .fromList([for (var i = 0; i < 0x10000; i++) i & 0xFF < i >> 8 ? i & 0xFF : i >> 8]);
final Uint8List _pairMaxs = .fromList([for (var i = 0; i < 0x10000; i++) i & 0xFF > i >> 8 ? i & 0xFF : i >> 8]);

/// The values of one block in one integer, because a list of objects is slower.
extension type const Block(int _bits) implements Object {
  /// Creates a block from its [average], its minimum [min] and its maximum [max].
  const Block.of({required int average, required int min, required int max})
    : _bits = average | (min << 8) | (max << 16);

  /// The brightness that the block adds to the threshold.
  int get average => _bits & 0xFF;

  /// The smallest brightness.
  int get min => (_bits >> 8) & 0xFF;

  /// The largest brightness.
  int get max => (_bits >> 16) & 0xFF;

  /// The difference between the largest and the smallest brightness.
  int get range => max - min;

  /// The block as an integer, to write it to a buffer.
  int get bits => _bits;
}

/// Measures each block of [grid] and writes it to [out]. Each block gets the average of its pixels.
///
/// The pixels of [packed] are the same as those of [brightness].
void measureBlocks(BlockGrid grid, Uint8List brightness, PackedPixels packed, {required Uint32List out}) {
  final (:words, :stride) = packed;
  for (var row = 0, index = 0; row < grid.rows; row++) {
    final y = grid.pixelY(row);
    for (var column = 0; column < grid.columns; column++, index++) {
      final x = grid.pixelX(column);
      final measured = x & 3 == 0
          ? _measureWords(stride, words, y * stride + (x >> 2))
          : _measureBytes(grid.width, brightness, y * grid.width + x);
      out[index] = Block.of(average: measured.sum >> 6, min: measured.min, max: measured.max).bits;
    }
  }
}

/// Writes the [measured] blocks to [out], with a new average for each block that has only one color.
void adjustFlatBlocks(Sensitivity sensitivity, BlockGrid grid, Uint32List measured, {required Uint32List out}) {
  for (var index = 0; index < grid.length; index++) {
    final block = Block(measured[index]);
    out[index] = block.range > sensitivity.minContrast
        ? block.bits
        : Block.of(
            average: _averageOfFlat(sensitivity, grid.columns, out, index: index, min: block.min),
            min: block.min,
            max: block.max,
          ).bits;
  }
}

/// The sum, the minimum and the maximum of the 64 pixels of a block.
extension type const _Measured(int _bits) implements Object {
  const _Measured.of(int sum, int min, int max) : _bits = min | (max << 8) | (sum << 16);

  int get min => _bits & 0xFF;
  int get max => (_bits >> 8) & 0xFF;
  int get sum => _bits >> 16;
}

/// The brightness of an image as words of 4 pixels. Each row has `stride` words.
typedef PackedPixels = ({Uint32List words, int stride});

/// Returns [brightness] as words of 4 pixels. Each row starts at a new word.
PackedPixels packPixels(BlockGrid grid, Uint8List brightness) {
  final BlockGrid(:width, :height) = grid;
  final stride = (width + 3) >> 2;
  if (width & 3 == 0) {
    return (words: .view(brightness.buffer, brightness.offsetInBytes, brightness.length >> 2), stride: stride);
  }

  final bytes = Uint8List(stride * height * 4);
  for (var y = 0; y < height; y++) {
    final start = y * stride * 4;
    bytes.setRange(start, start + width, brightness, y * width);
  }
  return (words: .view(bytes.buffer), stride: stride);
}

// These are faster than `math.min` and `math.max`, which also accept a `double`.
@pragma('vm:prefer-inline')
int _minOf(int a, int b) => a < b ? a : b;

@pragma('vm:prefer-inline')
int _maxOf(int a, int b) => a > b ? a : b;

_Measured _measureWords(int stride, Uint32List words, int start) {
  var sum = 0;
  var min = 0xFF;
  var max = 0;
  var (left, right, rowSum) = (-1, -1, 0);
  for (var row = 0, position = start; row < BlockGrid.side; row++, position += stride) {
    // In a picture with large modules, many rows are equal to the row above. They change only the sum.
    if (words[position] != left || words[position + 1] != right) {
      left = words[position];
      right = words[position + 1];
      final (a, b, c, d) = (left & 0xFFFF, left >> 16, right & 0xFFFF, right >> 16);
      rowSum = _pairSums[a] + _pairSums[b] + _pairSums[c] + _pairSums[d];
      min = _minOf(_minOf(_minOf(_minOf(min, _pairMins[a]), _pairMins[b]), _pairMins[c]), _pairMins[d]);
      max = _maxOf(_maxOf(_maxOf(_maxOf(max, _pairMaxs[a]), _pairMaxs[b]), _pairMaxs[c]), _pairMaxs[d]);
    }
    sum += rowSum;
  }
  return .of(sum, min, max);
}

_Measured _measureBytes(int stride, Uint8List brightness, int start) {
  var sum = 0;
  var min = 0xFF;
  var max = 0;
  for (var y = 0; y < BlockGrid.side; y++) {
    for (var x = 0; x < BlockGrid.side; x++) {
      final pixel = brightness[start + y * stride + x];
      sum += pixel;
      if (pixel < min) min = pixel;
      if (pixel > max) max = pixel;
    }
  }
  return .of(sum, min, max);
}

/// Returns the average for a block with one color, whose darkest pixel is [min].
///
/// Such a block does not show where the threshold is. Its value comes from the [blocks] to the left and above, which are
/// already complete, or is so low that the block becomes light.
int _averageOfFlat(Sensitivity sensitivity, int columns, Uint32List blocks, {required int index, required int min}) {
  final hasNeighbors = index >= columns && index % columns != 0;
  if (hasNeighbors) {
    final neighbors =
        Block(blocks[index - columns]).average +
        2 * Block(blocks[index - 1]).average +
        Block(blocks[index - columns - 1]).average;
    if (min * 4 < neighbors) return neighbors ~/ 4;
  }
  return math.max(min ~/ 2, min - sensitivity.maxDrop);
}
