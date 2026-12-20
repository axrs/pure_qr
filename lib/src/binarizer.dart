import 'dart:typed_data';

import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/block_grid.dart';
import 'package:pure_qr/src/block_measurer.dart';
import 'package:pure_qr/src/brightness.dart';
import 'package:pure_qr/src/debug.dart';
import 'package:pure_qr/src/decoder_state.dart';
import 'package:pure_qr/src/image.dart';
import 'package:pure_qr/src/threshold.dart';

/// The smallest side of an image, in blocks. The window of the threshold has this size.
const _minBlocks = 5;

/// Converts an image to black and white.
class Binarizer {
  /// Converts [image] to a [Bitmap] in which `true` is a dark pixel.
  ///
  /// The threshold is different for each block of pixels, because the light on a photo is not the same everywhere.
  ///
  /// A high [sensitivity] finds codes with a low contrast, but also noise.
  ///
  /// Throws an [Exception] if the data of the image is too short, or if the image is too small.
  static Bitmap toBitmap(QrImage image, {QrDecoderState? state, Sensitivity sensitivity = .normal}) {
    qrLog(() => 'Binarizer.toBitmap(size: ${image.width}x${image.height})');
    _checkImage(image);
    final grid = BlockGrid(width: image.width, height: image.height);
    final buffers = buffersOf(state);
    final brightness = buffers.brightness(image.width * image.height);
    writeBrightness(image, out: brightness);
    final blocks = buffers.blocks(grid.length);
    measureBlocks(grid, brightness, out: blocks, sensitivity: sensitivity);
    final threshold = Threshold(grid: grid, blocks: blocks, colorSpread: measureColorSpread(image));
    final bitmap = buffers.binarized..reset(width: image.width, height: image.height);
    _writeDarkPixels(grid, threshold, brightness, out: bitmap);
    return bitmap;
  }
}

void _checkImage(QrImage image) {
  final QrImage(:width, :height, :data) = image;
  if (data.length < (height - 1) * image.bytesPerRow + width * image.pixelStride) {
    throw Exception('toBitmap: image data length (${data.length}) is less than expected');
  }
  const minSide = BlockGrid.side * _minBlocks;
  if (width < minSide || height < minSide) throw Exception('image too small');
}

void _writeDarkPixels(BlockGrid grid, Threshold threshold, Uint8List brightness, {required Bitmap out}) {
  for (var row = 0; row < grid.rows; row++) {
    final y = grid.pixelY(row);
    for (var column = 0; column < grid.columns; column++) {
      final cut = threshold.cutOf(column: column, row: row);
      if (cut == Threshold.noDarkPixels) continue;
      _writeBlock(brightness, out, x: grid.pixelX(column), y: y, cut: cut);
    }
  }
}

/// Writes the pixels of a block that are not brighter than [cut].
///
/// This only adds dark pixels, so a block can overlap another block.
void _writeBlock(Uint8List brightness, Bitmap out, {required int x, required int y, required int cut}) {
  final Bitmap(valueWords: values, definedWords: defined, :width, :wordsPerRow) = out;
  final shift = x & 31;
  for (var row = y; row < y + BlockGrid.side; row++) {
    final start = row * width + x;
    var bits = 0;
    for (var i = 0; i < BlockGrid.side; i++) {
      if (brightness[start + i] <= cut) bits |= 1 << i;
    }
    final index = row * wordsPerRow + (x >> 5);
    final low = (bits << shift) & 0xFFFFFFFF;
    values[index] |= low;
    defined[index] |= low;
    if (shift <= 32 - BlockGrid.side) continue;
    final high = bits >> (32 - shift);
    values[index + 1] |= high;
    defined[index + 1] |= high;
  }
}
