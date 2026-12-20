import 'dart:math' as math;
import 'dart:typed_data';

/// Writes the transpose of a packed bitmap to [out]: the pixel (x, y) goes to (y, x).
///
/// The [words] have [height] rows of [width] pixels. The function changes blocks of 32 x 32 pixels, because this is much
/// faster than one pixel at a time.
void transposeWords(Uint32List words, {required int width, required int height, required Uint32List out}) {
  final perRow = (width + 31) >> 5;
  final perColumn = (height + 31) >> 5;
  final block = Uint32List(32);
  for (var top = 0; top < perColumn; top++) {
    final rows = math.min(32, height - 32 * top);
    for (var left = 0; left < perRow; left++) {
      for (var i = 0; i < 32; i++) {
        block[i] = i < rows ? words[(32 * top + i) * perRow + left] : 0;
      }
      _transposeBlock(block);
      final columns = math.min(32, width - 32 * left);
      for (var i = 0; i < columns; i++) {
        out[(32 * left + i) * perColumn + top] = block[i];
      }
    }
  }
}

/// Exchanges the two halves of the block that are not on the diagonal, and then does the same in smaller parts.
void _transposeBlock(Uint32List block) {
  _exchange(block, distance: 16, mask: 0x0000FFFF);
  _exchange(block, distance: 8, mask: 0x00FF00FF);
  _exchange(block, distance: 4, mask: 0x0F0F0F0F);
  _exchange(block, distance: 2, mask: 0x33333333);
  _exchange(block, distance: 1, mask: 0x55555555);
}

/// Exchanges pixels with the row that is [distance] rows below. The [mask] has the first pixels of each pair.
@pragma('vm:prefer-inline')
void _exchange(Uint32List block, {required int distance, required int mask}) {
  for (var start = 0; start < 32; start += 2 * distance) {
    for (var i = start; i < start + distance; i++) {
      final above = block[i];
      final below = block[i + distance];
      final difference = ((above >> distance) ^ below) & mask;
      block[i] = above ^ (difference << distance);
      block[i + distance] = below ^ difference;
    }
  }
}
