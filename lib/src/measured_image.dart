import 'dart:typed_data';

import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/block_grid.dart';
import 'package:pure_qr/src/block_measurer.dart';
import 'package:pure_qr/src/brightness.dart';
import 'package:pure_qr/src/contrast_map.dart';
import 'package:pure_qr/src/decoder_state.dart';
import 'package:pure_qr/src/image.dart';
import 'package:pure_qr/src/threshold.dart';

/// The smallest side of an image, in pixels. The window of the threshold has a side of 5 blocks.
const kMinImageSide = 5 * BlockGrid.side;

/// The brightness of an image and the measurements of its blocks.
///
/// The measurements need most of the time. One measured image can give a bitmap for each [Sensitivity].
final class MeasuredImage {
  const MeasuredImage._(
    this._grid, {
    required this._brightness,
    required this._packed,
    required this._blocks,
    required this._colorSpread,
  });

  /// Measures [image]. The result uses the [buffers], so it is not valid after the next image.
  ///
  /// Make sure that the image has the data for its size, and the side [kMinImageSide] or more.
  factory MeasuredImage.of(QrImage image, {required DecoderBuffers buffers}) {
    final grid = BlockGrid(width: image.width, height: image.height);
    final brightness = buffers.brightness(image.width * image.height);
    writeBrightness(image, out: brightness);
    final blocks = buffers.blocks(grid.length);
    final packed = packPixels(grid, brightness);
    measureBlocks(grid, brightness, packed, out: blocks);
    return ._(
      grid,
      brightness: brightness,
      packed: packed,
      blocks: blocks,
      colorSpread: measureColorSpread(image),
    );
  }

  final BlockGrid _grid;
  final Uint8List _brightness;
  final PackedPixels _packed;
  final Uint32List _blocks;
  final double _colorSpread;

  /// Shows the parts of the image that can have a code with very small modules.
  ContrastMap get contrast => .of(_grid, _blocks);

  /// Returns `true` if a block has contrast after a change of each pixel with [tone]. A darker pixel must stay darker.
  bool hasContrastWith(int Function(int value) tone) {
    for (var index = 0; index < _grid.length; index++) {
      final block = Block(_blocks[index]);
      if (tone(block.max) - tone(block.min) >= kMinContrast) return true;
    }
    return false;
  }

  /// The brightness as a grayscale image.
  QrImage get gray => .new(width: _grid.width, height: _grid.height, data: _brightness, format: .grayscale);

  /// Returns a bitmap in which `true` is a dark pixel. The function writes to [out] if it is not `null`.
  Bitmap toBitmap({Sensitivity sensitivity = .normal, Bitmap? out}) {
    final blocks = Uint32List(_grid.length);
    adjustFlatBlocks(sensitivity, _grid, _blocks, out: blocks);
    final threshold = Threshold(grid: _grid, blocks: blocks, colorSpread: _colorSpread);
    final bitmap = (out ?? Bitmap(width: _grid.width, height: _grid.height))
      ..reset(width: _grid.width, height: _grid.height);
    _writeDarkPixels(threshold, out: bitmap);
    return bitmap;
  }

  void _writeDarkPixels(Threshold threshold, {required Bitmap out}) {
    final bits = Uint8List(BlockGrid.side);
    for (var row = 0, index = 0; row < _grid.rows; row++) {
      final y = _grid.pixelY(row);
      for (var column = 0; column < _grid.columns; column++, index++) {
        final cut = threshold.cutOf(column: column, row: row);
        if (cut == Threshold.noDarkPixels) continue;
        final x = _grid.pixelX(column);
        if (cut >= Block(_blocks[index]).max) {
          bits.fillRange(0, bits.length, 0xFF);
        } else if (x & 3 == 0) {
          _compareWords(_packed, y * _packed.stride + (x >> 2), cut: cut, out: bits);
        } else {
          _compareBytes(_brightness, y * _grid.width + x, stride: _grid.width, cut: cut, out: bits);
        }
        _addBlock(bits, out, x: x, y: y);
      }
    }
  }
}

/// Writes a byte for each row of a block to [out]. A bit of it is set if the pixel is not brighter than [cut].
void _compareBytes(Uint8List brightness, int start, {required int stride, required int cut, required Uint8List out}) {
  for (var y = 0; y < BlockGrid.side; y++) {
    var bits = 0;
    for (var x = 0; x < BlockGrid.side; x++) {
      if (brightness[start + y * stride + x] <= cut) bits |= 1 << x;
    }
    out[y] = bits;
  }
}

/// Does the same as [_compareBytes], but compares 4 pixels at the same time.
///
/// Each pixel gets 16 bits of a word. The bit 8 of `256 + cut - pixel` is set if the pixel is not brighter than [cut].
void _compareWords(PackedPixels packed, int start, {required int cut, required Uint8List out}) {
  final (:words, :stride) = packed;
  final limits = 0x01000100 + cut * 0x00010001;
  for (var y = 0, i = start; y < BlockGrid.side; y++, i += stride) {
    final left = words[i];
    final right = words[i + 1];
    // The bits for the pixels 0, 1, 4 and 5 go to the same positions, and those for 2, 3, 6 and 7 go 14 bits higher.
    final bits =
        ((limits - (left & 0x00FF00FF)) & 0x01000100) >> 8 |
        ((limits - (left >> 8 & 0x00FF00FF)) & 0x01000100) >> 7 |
        ((limits - (right & 0x00FF00FF)) & 0x01000100) >> 4 |
        ((limits - (right >> 8 & 0x00FF00FF)) & 0x01000100) >> 3;
    out[y] = bits | bits >> 14;
  }
}

/// Adds the dark pixels of a block to [out]. Thus a block can overlap another block.
void _addBlock(Uint8List rows, Bitmap out, {required int x, required int y}) {
  final Bitmap(valueWords: values, definedWords: defined, :wordsPerRow) = out;
  final shift = x & 31;
  var index = y * wordsPerRow + (x >> 5);
  for (var i = 0; i < BlockGrid.side; i++, index += wordsPerRow) {
    final low = (rows[i] << shift) & 0xFFFFFFFF;
    values[index] |= low;
    defined[index] |= low;
    if (shift <= 32 - BlockGrid.side) continue;
    final high = rows[i] >> (32 - shift);
    values[index + 1] |= high;
    defined[index + 1] |= high;
  }
}
