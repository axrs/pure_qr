import 'dart:math' as math;

/// The blocks of 8 x 8 pixels that cover an image.
///
/// If a side of the image is not a multiple of 8, the last blocks overlap the blocks before them.
final class BlockGrid {
  /// Creates the grid for an image of [width] x [height] pixels.
  const BlockGrid({required this.width, required this.height})
    : columns = (width + side - 1) ~/ side,
      rows = (height + side - 1) ~/ side;

  /// The side of a block, in pixels.
  static const int side = 8;

  /// The width of the image, in pixels.
  final int width;

  /// The height of the image, in pixels.
  final int height;

  /// The number of blocks next to each other.
  final int columns;

  /// The number of blocks from the top to the bottom.
  final int rows;

  /// The number of blocks.
  int get length => columns * rows;

  /// Returns the left pixel of the blocks of [column].
  int pixelX(int column) => math.min(column * side, width - side);

  /// Returns the top pixel of the blocks of [row].
  int pixelY(int row) => math.min(row * side, height - side);
}
