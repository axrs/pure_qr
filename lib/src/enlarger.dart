import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/block_grid.dart';
import 'package:pure_qr/src/block_measurer.dart';
import 'package:pure_qr/src/image.dart';
import 'package:pure_qr/src/threshold.dart';

/// The number of pixels of the bitmap for one pixel of the image, in each direction.
const kEnlargement = 2;

/// The side of a block in the image. In the bitmap, it has the side [BlockGrid.side].
const _side = BlockGrid.side ~/ kEnlargement;

/// The smallest side of an image.
const _minSide = 5 * BlockGrid.side;

/// The brightness of an image, with a border of one pixel. The `stride` is the length of a row.
typedef _Pixels = ({Uint8List bytes, int stride});

/// Returns [image] in black and white, with two times its width and its height. `true` is a dark pixel.
///
/// This finds codes whose modules have only two or three pixels. A light module between two dark modules is then almost
/// as dark as they are. Thus the function first makes the image sharper. The limit between dark and light also uses a
/// smaller area of the image.
///
/// The image must be grayscale, with no padding. The bitmap does not have the last pixels of a row or a column if their
/// number is not a multiple of 4. Returns `null` if the image is too small.
Bitmap? enlarge(QrImage image) {
  final width = image.width ~/ _side * _side;
  final height = image.height ~/ _side * _side;
  if (width < _minSide || height < _minSide) return null;
  final pixels = _sharpen(image, width: width, height: height);
  final grid = BlockGrid(width: width * kEnlargement, height: height * kEnlargement);
  final measured = _measure(grid, pixels);
  final blocks = Uint32List(grid.length);
  adjustFlatBlocks(.medium, grid, measured, out: blocks);
  final threshold = Threshold(grid: grid, blocks: blocks, colorSpread: 0);
  final bitmap = Bitmap(width: grid.width, height: grid.height);
  _writeDarkPixels(grid, threshold, pixels, measured: measured, out: bitmap);
  return bitmap;
}

/// Returns the first [width] x [height] pixels of [image], with more difference between a pixel and its neighbors.
///
/// The result has one more pixel on each side, which is a copy of the nearest pixel.
_Pixels _sharpen(QrImage image, {required int width, required int height}) {
  final QrImage(:data, width: sourceStride) = image;
  final stride = width + 2;
  final out = Uint8List(stride * (height + 2));
  final sums = Uint16List(width);
  for (var y = 0; y < height; y++) {
    final start = y * sourceStride;
    final above = math.max(0, y - 1) * sourceStride;
    final below = math.min(image.height - 1, y + 1) * sourceStride;
    for (var x = 0; x < width; x++) {
      sums[x] = data[above + x] + 2 * data[start + x] + data[below + x];
    }
    _sharpenRow(data, sums, start: start, out: out, position: (y + 1) * stride + 1);
  }
  _copyRow(out, from: stride, to: 0, length: stride);
  _copyRow(out, from: height * stride, to: (height + 1) * stride, length: stride);
  return (bytes: out, stride: stride);
}

void _copyRow(Uint8List bytes, {required int from, required int to, required int length}) {
  for (var i = 0; i < length; i++) {
    bytes[to + i] = bytes[from + i];
  }
}

/// Writes one row from [position]. The element `x` of [sums] has the weighted sum of the pixels above, at and below the
/// pixel `x` of the row.
void _sharpenRow(
  Uint8List data,
  Uint16List sums, {
  required int start,
  required Uint8List out,
  required int position,
}) {
  final last = sums.length - 1;
  for (var x = 0; x <= last; x++) {
    final left = sums[x == 0 ? 0 : x - 1];
    final right = sums[x == last ? last : x + 1];
    // The pixel, and two times its difference from the average of the 9 pixels around it.
    final value = (48 * data[start + x] - 2 * (left + 2 * sums[x] + right)) >> 4;
    out[position + x] = value < 0
        ? 0
        : value > 0xFF
        ? 0xFF
        : value;
  }
  out[position - 1] = out[position];
  out[position + last + 1] = out[position + last];
}

/// Measures each block of [grid]. A block has 4 x 4 of the [pixels].
Uint32List _measure(BlockGrid grid, _Pixels pixels) {
  final blocks = Uint32List(grid.length);
  for (var row = 0, index = 0; row < grid.rows; row++) {
    for (var column = 0; column < grid.columns; column++, index++) {
      blocks[index] = _measureBlock(pixels, _startOf(pixels, column: column, row: row)).bits;
    }
  }
  return blocks;
}

/// Returns the position of the first pixel of a block.
int _startOf(_Pixels pixels, {required int column, required int row}) =>
    (row * _side + 1) * pixels.stride + column * _side + 1;

Block _measureBlock(_Pixels pixels, int start) {
  final (:bytes, :stride) = pixels;
  var sum = 0;
  var min = 0xFF;
  var max = 0;
  for (var y = 0, i = start; y < _side; y++, i += stride - _side) {
    for (var x = 0; x < _side; x++, i++) {
      final pixel = bytes[i];
      sum += pixel;
      if (pixel < min) min = pixel;
      if (pixel > max) max = pixel;
    }
  }
  return .of(average: sum ~/ (_side * _side), min: min, max: max);
}

void _writeDarkPixels(
  BlockGrid grid,
  Threshold threshold,
  _Pixels pixels, {
  required Uint32List measured,
  required Bitmap out,
}) {
  final bits = Uint8List(BlockGrid.side);
  for (var row = 0, index = 0; row < grid.rows; row++) {
    for (var column = 0; column < grid.columns; column++, index++) {
      final cut = threshold.cutOf(column: column, row: row);
      if (cut == Threshold.noDarkPixels) continue;
      if (cut >= Block(measured[index]).max) {
        // All the pixels are dark, so the function does not need to calculate them.
        bits.fillRange(0, bits.length, 0xFF);
      } else {
        _enlargeBlock(
          pixels,
          _startOf(pixels, column: column, row: row),
          cut: cut,
          out: bits,
        );
      }
      _writeBlock(bits, out, column: column, row: row);
    }
  }
}

/// Writes the bits of the dark pixels in the 8 rows of a block to [out].
void _enlargeBlock(_Pixels pixels, int start, {required int cut, required Uint8List out}) {
  final (:bytes, :stride) = pixels;
  for (var y = 0; y < BlockGrid.side; y++) {
    final near = start + (y >> 1) * stride;
    out[y] = _darkBitsOf(bytes, near, y.isEven ? near - stride : near + stride, limit: 16 * cut + 8);
  }
}

/// Returns the bits of the 8 pixels between the rows [near] and [far] with a brightness below [limit].
///
/// A pixel of the bitmap is between 4 pixels of the image. Its brightness has 9, 3, 3 and 1 parts of them, so the limit
/// is for a sum of 16 parts. The loop is written out, because most of the time is here.
int _darkBitsOf(Uint8List bytes, int near, int far, {required int limit}) {
  final before = 3 * bytes[near - 1] + bytes[far - 1];
  final first = 3 * bytes[near] + bytes[far];
  final second = 3 * bytes[near + 1] + bytes[far + 1];
  final third = 3 * bytes[near + 2] + bytes[far + 2];
  final fourth = 3 * bytes[near + 3] + bytes[far + 3];
  final after = 3 * bytes[near + 4] + bytes[far + 4];
  return _isBelow(3 * first + before, limit) |
      _isBelow(3 * first + second, limit) << 1 |
      _isBelow(3 * second + first, limit) << 2 |
      _isBelow(3 * second + third, limit) << 3 |
      _isBelow(3 * third + second, limit) << 4 |
      _isBelow(3 * third + fourth, limit) << 5 |
      _isBelow(3 * fourth + third, limit) << 6 |
      _isBelow(3 * fourth + after, limit) << 7;
}

/// Returns 1 if [value] is less than [limit], and 0 if not. The two values have 12 bits. This is faster than a condition.
@pragma('vm:prefer-inline')
int _isBelow(int value, int limit) => ((value - limit) >> 13) & 1;

/// Writes the 8 rows of [bits] to the block at ([column], [row]) of [out].
void _writeBlock(Uint8List bits, Bitmap out, {required int column, required int row}) {
  final Bitmap(valueWords: values, definedWords: defined, :wordsPerRow) = out;
  final shift = (column & 3) * BlockGrid.side;
  var index = row * BlockGrid.side * wordsPerRow + (column >> 2);
  for (var y = 0; y < BlockGrid.side; y++, index += wordsPerRow) {
    values[index] |= bits[y] << shift;
    defined[index] |= bits[y] << shift;
  }
}
