import 'dart:typed_data';

import 'package:pure_qr/src/bounds.dart';
import 'package:pure_qr/src/decode_options.dart';

/// Extracted image data for a decoded QR code.
class QrResultImage {
  /// Creates result image data.
  const QrResultImage({
    required this.width,
    required this.height,
    required this.data,
    required this.format,
    required this.mode,
    required this.sourceRect,
    required this.bytesPerRow,
    required this.pixelStride,
  });

  /// Width in pixels.
  final int width;

  /// Height in pixels.
  final int height;

  /// Raw pixel data.
  final Uint8List data;

  /// Pixel format of [data].
  final QrResultImageFormat format;

  /// Extraction mode used.
  final QrResultImageMode mode;

  /// Region of the source image this data represents (clipped to source bounds).
  final QrRect sourceRect;

  /// Number of bytes between the start of one row and the next.
  final int bytesPerRow;

  /// Number of bytes between the start of one pixel and the next.
  final int pixelStride;
}
