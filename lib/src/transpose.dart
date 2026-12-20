import 'dart:math' as math;
import 'dart:typed_data';

/// The modules that each step of [_transposeBlock] exchanges, and the distance between them.
const _steps = [(16, 0x0000FFFF), (8, 0x00FF00FF), (4, 0x0F0F0F0F), (2, 0x33333333), (1, 0x55555555)];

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
  for (final (distance, mask) in _steps) {
    for (var i = 0; i < 32; i = (i + distance + 1) & ~distance) {
      final difference = ((block[i] >> distance) ^ block[i + distance]) & mask;
      block[i] ^= difference << distance;
      block[i + distance] ^= difference;
    }
  }
}
