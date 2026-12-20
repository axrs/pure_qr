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

/// Returns a copy of [image] with larger differences between its dark pixels.
///
/// In a photo with a very bright light, a code in a shadow uses only some values near 0. The image must be grayscale,
/// with no padding.
QrImage brightenShadows(QrImage image) {
  final QrImage(:width, :height, :data) = image;
  final out = Uint8List(width * height);
  for (var i = 0; i < out.length; i++) {
    out[i] = _table[data[i]];
  }
  return QrImage(width: width, height: height, data: out, format: .grayscale);
}
