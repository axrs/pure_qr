import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_qr/src/image.dart';

/// The table shows more differences below this brightness, and fewer above it.
const _shadowLimit = 8;

/// The new brightness for each brightness.
final Uint8List _table = .fromList([
  for (var value = 0; value < 256; value++)
    (255 * math.log(1 + value / _shadowLimit) / math.log(1 + 255 / _shadowLimit)).round(),
]);

/// Returns the new brightness of a pixel with the brightness [value].
int brightenPixel(int value) => _table[value];

/// Returns a copy of [image] with larger differences between its dark pixels.
///
/// In a photo with a very bright light, a code in a shadow uses only some values near 0. The image must be grayscale,
/// with no padding.
QrImage brightenShadows(QrImage image) {
  final QrImage(:width, :height, :data) = image;
  final out = Uint8List(width * height);
  // One read and one write for 4 pixels are faster than 4 of them. The words need a start at a multiple of 4.
  final isAligned = data.offsetInBytes & 3 == 0;
  final count = isAligned ? out.length >> 2 : 0;
  _brightenWords(.view(data.buffer, isAligned ? data.offsetInBytes : 0, count), out: .view(out.buffer, 0, count));
  for (var i = 4 * count; i < out.length; i++) {
    out[i] = _table[data[i]];
  }
  return QrImage(width: width, height: height, data: out, format: .grayscale);
}

void _brightenWords(Uint32List words, {required Uint32List out}) {
  final table = _table;
  for (var i = 0; i < words.length; i++) {
    final word = words[i];
    out[i] =
        table[word & 0xFF] | table[word >> 8 & 0xFF] << 8 | table[word >> 16 & 0xFF] << 16 | table[word >> 24] << 24;
  }
}
