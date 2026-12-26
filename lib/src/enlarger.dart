import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/block_grid.dart';
import 'package:pure_qr/src/block_measurer.dart';
import 'package:pure_qr/src/contrast_map.dart';
import 'package:pure_qr/src/image.dart';
import 'package:pure_qr/src/threshold.dart';

/// The number of pixels of the bitmap for one pixel of the image, in each direction.
const kEnlargement = 2;

/// The side of a block in the image. In the bitmap, it has the side [BlockGrid.side].
const _side = BlockGrid.side ~/ kEnlargement;

/// The number of blocks of this file next to each other in a block of the [ContrastMap]. Each of them is one word wide.
const _wordsPerBlock = BlockGrid.side ~/ _side;

/// The smallest side of an image.
const _minSide = 5 * BlockGrid.side;

/// The brightness of an image as words of 4 pixels, with a border of one word on each side.
///
/// The `stride` is the number of words in a row. Only the pixel of the border that is next to the image has a value.
typedef _Pixels = ({Uint32List words, int stride});

/// Two pixels in one word, with 16 bits for each. Thus the functions of this file calculate two pixels at the same time.
const _pairMask = 0x00FF00FF;
const _pairOnes = 0x00010001;

/// Returns [image] in black and white, with two times its width and its height. `true` is a dark pixel.
///
/// This finds codes whose modules have only two or three pixels. A light module between two dark modules is then almost
/// as dark as they are. Thus the function first makes the image sharper. The limit between dark and light also uses a
/// smaller area of the image.
///
/// The image must be grayscale, with no padding. The bitmap does not have the last pixels of a row or a column if their
/// number is not a multiple of 4. The parts of the image with no contrast, as [contrast] shows, are light.
///
/// Returns `null` if the image is too small, or if it has no contrast.
Bitmap? enlarge(QrImage image, ContrastMap contrast) {
  final width = image.width ~/ _side * _side;
  final height = image.height ~/ _side * _side;
  if (width < _minSide || height < _minSide || contrast.isFlat) return null;
  final pixels = _sharpen(image, contrast, width: width, height: height);
  final grid = BlockGrid(width: width * kEnlargement, height: height * kEnlargement);
  final measured = _measure(grid, pixels, contrast);
  final blocks = Uint32List(grid.length);
  adjustFlatBlocks(.medium, grid, measured, out: blocks);
  final threshold = Threshold(grid: grid, blocks: blocks, colorSpread: 0);
  final bitmap = Bitmap(width: grid.width, height: grid.height);
  _writeDarkPixels(grid, threshold, pixels, contrast: contrast, measured: measured, out: bitmap);
  return bitmap;
}

/// Returns the first [width] x [height] pixels of [image], with more difference between a pixel and its neighbors.
///
/// The result has one more pixel on each side, which is a copy of the nearest pixel. The pixels that are not near a part
/// with [contrast] have no value.
_Pixels _sharpen(QrImage image, ContrastMap contrast, {required int width, required int height}) {
  final packed = packPixels(BlockGrid(width: image.width, height: image.height), image.data);
  final count = width ~/ _side;
  final stride = count + 2;
  final out = Uint32List(stride * (height + 2));
  final spans = [for (var row = 0; row * BlockGrid.side < height; row++) _spansOf(contrast, row: row, count: count)];
  for (var y = 0; y < height; y++) {
    final rows = (
      above: math.max(0, y - 1) * packed.stride,
      middle: y * packed.stride,
      below: math.min(image.height - 1, y + 1) * packed.stride,
    );
    for (final (:start, :end) in spans[y ~/ BlockGrid.side]) {
      _sharpenRow(packed.words, rows, start: start, end: end, count: count, out: out, position: (y + 1) * stride + 1);
    }
  }
  out
    ..setRange(0, stride, out, stride)
    ..setRange((height + 1) * stride, (height + 2) * stride, out, height * stride);
  return (words: out, stride: stride);
}

/// The words of a row from `start` to `end`, without the word at `end`.
typedef _Span = ({int start, int end});

/// Returns the words, from 0 to [count], in the blocks of a [row] that are near a part with [contrast].
List<_Span> _spansOf(ContrastMap contrast, {required int row, required int count}) {
  final spans = <_Span>[];
  int? start;
  for (var word = 0; word <= count; word += _wordsPerBlock) {
    final isNear = word < count && contrast.isNearCode(column: word ~/ _wordsPerBlock, row: row);
    if (isNear) {
      start ??= word;
    } else if (start != null) {
      spans.add((start: start, end: word));
      start = null;
    }
  }
  // The last block can have only one word.
  if (start != null) spans.add((start: start, end: count));
  return spans;
}

/// The positions of the first words of three rows.
typedef _Rows = ({int above, int middle, int below});

/// Writes the words from [start] to [end] of one row. The row has [count] words, and its first word is at [position].
///
/// The new pixel is the pixel, and two times its difference from the average of the 9 pixels around it. In this average,
/// the pixel has the weight 4, its nearest neighbors have 2, and the others have 1.
void _sharpenRow(
  Uint32List words,
  _Rows rows, {
  required int start,
  required int end,
  required int count,
  required Uint32List out,
  required int position,
}) {
  final (:above, :middle, :below) = rows;
  // A sum has the three pixels above each other. The `even` sums are for the pixels 0 and 2, and the `odd` for 1 and 3.
  var even = _sumPair(words[above + start], words[middle + start], words[below + start]);
  final first = start == 0 ? 0 : start - 1;
  var before = start == 0
      ? even & 0xFFFF
      : _sumPair(words[above + first] >> 8, words[middle + first] >> 8, words[below + first] >> 8) >> 16;
  for (var i = start; i < end; i++) {
    final word = words[middle + i];
    final odd = _sumPair(words[above + i] >> 8, word >> 8, words[below + i] >> 8);
    final isLast = i == count - 1;
    final next = isLast ? odd >> 16 : _sumPair(words[above + i + 1], words[middle + i + 1], words[below + i + 1]);
    final aroundEven = ((odd & 0xFFFF) << 16 | before) + 2 * even + odd;
    final aroundOdd = even + 2 * odd + ((next & 0xFFFF) << 16 | even >> 16);
    out[position + i] = _sharpPair(word & _pairMask, aroundEven) | _sharpPair(word >> 8 & _pairMask, aroundOdd) << 8;
    before = odd >> 16;
    even = next;
  }
  out[position - 1] = (out[position] & 0xFF) << 24;
  out[position + count] = out[position + count - 1] >> 24;
}

@pragma('vm:prefer-inline')
int _sumPair(int above, int middle, int below) => (above & _pairMask) + 2 * (middle & _pairMask) + (below & _pairMask);

/// Returns `(48 * pixel - 2 * around) / 16` for each pixel of a pair, with the limits 0 and 255.
@pragma('vm:prefer-inline')
int _sharpPair(int pixels, int around) {
  // The addition of 512 prevents negative values. Thus the bits 8 to 10 show if the result is out of the limits.
  final values = (48 * pixels + 0x20002000 - 2 * around) >> 4;
  final isPositive = (values >> 9 | values >> 10) & _pairOnes;
  final isTooLarge = (values >> 10 | (values >> 9 & values >> 8)) & _pairOnes;
  return (values & _pairMask | isTooLarge * 0xFF) & isPositive * 0xFF;
}

/// Measures each block of [grid]. A block has 4 x 4 of the [pixels], so each of its rows is one word.
///
/// A block that is not near a part with [contrast] gets the measurements of the large block around it.
Uint32List _measure(BlockGrid grid, _Pixels pixels, ContrastMap contrast) {
  final blocks = Uint32List(grid.length);
  for (var row = 0, index = 0; row < grid.rows; row++) {
    final start = _startOf(pixels, row: row);
    for (var column = 0; column < grid.columns; column++, index++) {
      final (x, y) = (column ~/ _wordsPerBlock, row ~/ _wordsPerBlock);
      blocks[index] = contrast.isNearCode(column: x, row: y)
          ? measureSmallBlock(pixels.words, start + column, stride: pixels.stride).bits
          : contrast.blockAt(column: x, row: y).bits;
    }
  }
  return blocks;
}

/// Returns the position of the first word of the first block in a [row] of blocks.
int _startOf(_Pixels pixels, {required int row}) => (row * _side + 1) * pixels.stride + 1;

void _writeDarkPixels(
  BlockGrid grid,
  Threshold threshold,
  _Pixels pixels, {
  required ContrastMap contrast,
  required Uint32List measured,
  required Bitmap out,
}) {
  final rowLength = BlockGrid.side * out.wordsPerRow;
  for (var row = 0, index = 0; row < grid.rows; row++) {
    final start = _startOf(pixels, row: row);
    for (var column = 0; column < grid.columns; column++, index++) {
      if (!contrast.canHaveCode(column: column ~/ _wordsPerBlock, row: row ~/ _wordsPerBlock)) continue;
      final cut = threshold.cutOf(column: column, row: row);
      if (cut == Threshold.noDarkPixels) continue;
      final block = (index: row * rowLength + (column >> 2), shift: (column & 3) * BlockGrid.side);
      if (cut >= Block(measured[index]).max) {
        // All the pixels are dark, so the function does not need to calculate them.
        for (var y = 0; y < BlockGrid.side; y++) {
          _addBits(out, block.index + y * out.wordsPerRow, 0xFF << block.shift);
        }
      } else {
        _enlargeBlock(pixels, start + column, cut: cut, block: block, out: out);
      }
    }
  }
}

@pragma('vm:prefer-inline')
void _addBits(Bitmap out, int index, int bits) {
  out.valueWords[index] |= bits;
  out.definedWords[index] |= bits;
}

/// Writes the dark pixels in the 8 rows of a block to [out].
///
/// A pixel of the bitmap is between 4 pixels of the image. Its brightness has 9, 3, 3 and 1 parts of them, so the limit
/// is for a sum of 16 parts.
void _enlargeBlock(
  _Pixels pixels,
  int start, {
  required int cut,
  required ({int index, int shift}) block,
  required Bitmap out,
}) {
  final (:words, :stride) = pixels;
  final Bitmap(valueWords: values, definedWords: defined, :wordsPerRow) = out;
  // The highest bit of each half of a difference is set if the sum is below the limit.
  final limits = 0x80008000 + (16 * cut + 7) * _pairOnes;
  for (var y = 0, near = start, index = block.index; y < _side; y++, near += stride, index += 2 * wordsPerRow) {
    // Three parts of the near row are the same for the two rows of the bitmap.
    final word = words[near];
    final row = (
      even: 3 * (word & _pairMask),
      odd: 3 * (word >> 8 & _pairMask),
      before: 3 * (words[near - 1] >> 24),
      after: 3 * (words[near + 1] & 0xFF),
    );
    final upper = _darkBitsOf(words, row, near - stride, limits: limits) << block.shift;
    final lower = _darkBitsOf(words, row, near + stride, limits: limits) << block.shift;
    values[index] |= upper;
    defined[index] |= upper;
    values[index + wordsPerRow] |= lower;
    defined[index + wordsPerRow] |= lower;
  }
}

/// Three times the brightness of a word of pixels, and of the pixels before and after it.
typedef _NearRow = ({int even, int odd, int before, int after});

/// Returns the bits of the 8 pixels between the rows [near] and [far] that are below the limit.
@pragma('vm:prefer-inline')
int _darkBitsOf(Uint32List words, _NearRow near, int far, {required int limits}) {
  final word = words[far];
  final even = near.even + (word & _pairMask);
  final odd = near.odd + (word >> 8 & _pairMask);
  final before = near.before + (words[far - 1] >> 24);
  final after = near.after + (words[far + 1] & 0xFF);
  return _highBits(limits - 3 * even - ((odd & 0xFFFF) << 16 | before)) |
      _highBits(limits - 3 * even - odd) << 1 |
      _highBits(limits - 3 * odd - even) << 2 |
      _highBits(limits - 3 * odd - (after << 16 | even >> 16)) << 3;
}

/// Moves the bit 15 to the bit 0, and the bit 31 to the bit 4.
@pragma('vm:prefer-inline')
int _highBits(int pair) => (pair >> 15 & 1) | (pair >> 27 & 0x10);
