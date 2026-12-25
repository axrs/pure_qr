import 'dart:typed_data';

/// Supported pixel formats for decoding.
enum ImageFormat {
  /// 3 bytes per pixel: red, green, blue.
  rgb,

  /// 4 bytes per pixel: red, green, blue, alpha (alpha is ignored).
  rgba,

  /// 1 byte per pixel: brightness.
  grayscale,
}

/// A raw input image to decode: pixel dimensions plus packed pixel [data] in the
/// given [format].
class CodeImage {
  /// Creates an image description over the raw pixel [data].
  const CodeImage({
    required this.width,
    required this.height,
    required this.data,
    required this.format,
    int? bytesPerRow,
    int? pixelStride,
  }) : bytesPerRow = bytesPerRow ?? (format == .rgb ? width * 3 : (format == .rgba ? width * 4 : width)),
       pixelStride = pixelStride ?? (format == .rgb ? 3 : (format == .rgba ? 4 : 1));

  /// Width in pixels.
  final int width;

  /// Height in pixels.
  final int height;

  /// Packed pixel bytes, row-major.
  final Uint8List data;

  /// Pixel format of [data].
  final ImageFormat format;

  /// Number of bytes between the start of one row and the next.
  final int bytesPerRow;

  /// Number of bytes between the start of one pixel and the next.
  final int pixelStride;

  /// Number of bytes per pixel implied by [format].
  int get bytesPerPixel {
    switch (format) {
      case .rgb:
        return 3;
      case .rgba:
        return 4;
      case .grayscale:
        return 1;
    }
  }
}
