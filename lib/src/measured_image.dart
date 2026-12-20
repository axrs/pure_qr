import 'dart:typed_data';

import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/block_grid.dart';
import 'package:pure_qr/src/block_measurer.dart';
import 'package:pure_qr/src/brightness.dart';
import 'package:pure_qr/src/decoder_state.dart';
import 'package:pure_qr/src/image.dart';
import 'package:pure_qr/src/threshold.dart';

/// The smallest side of an image, in blocks. The window of the threshold has this size.
const _minBlocks = 5;

/// The brightness of an image and the measurements of its blocks.
///
/// The measurements need most of the time. One measured image can give a bitmap for each [Sensitivity].
final class MeasuredImage {
  const MeasuredImage._(this._grid, {required this._brightness, required this._blocks, required this._colorSpread});

  /// Measures [image]. The result uses the [buffers], so it is not valid after the next image.
  ///
  /// Throws an [Exception] if the data of the image is too short, or if the image is too small.
  factory MeasuredImage.of(QrImage image, {required DecoderBuffers buffers}) {
    _checkImage(image);
    final grid = BlockGrid(width: image.width, height: image.height);
    final brightness = buffers.brightness(image.width * image.height);
    writeBrightness(image, out: brightness);
    final blocks = buffers.blocks(grid.length);
    measureBlocks(grid, brightness, out: blocks);
    return ._(grid, brightness: brightness, blocks: blocks, colorSpread: measureColorSpread(image));
  }

  final BlockGrid _grid;
  final Uint8List _brightness;
  final Uint32List _blocks;
  final double _colorSpread;

  /// The brightness as a grayscale image.
  QrImage get gray => .new(width: _grid.width, height: _grid.height, data: _brightness, format: .grayscale);

  /// Returns a bitmap in which `true` is a dark pixel. The function writes to [out] if it is not `null`.
  Bitmap toBitmap({Sensitivity sensitivity = .normal, Bitmap? out}) {
    final blocks = Uint32List(_grid.length);
    adjustFlatBlocks(sensitivity, _grid, _blocks, out: blocks);
    final threshold = Threshold(grid: _grid, blocks: blocks, colorSpread: _colorSpread);
    final bitmap = (out ?? Bitmap(width: _grid.width, height: _grid.height))
      ..reset(width: _grid.width, height: _grid.height);
    _writeDarkPixels(_grid, threshold, _brightness, out: bitmap);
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
