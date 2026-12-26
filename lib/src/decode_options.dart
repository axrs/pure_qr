/// Modes for returning image data in [QrResultImageOptions].
enum QrResultImageMode {
  /// Do not return image data. Default.
  none,

  /// Return rectangular source crop around the detected QR code.
  crop,

  /// Return perspective-corrected square QR image.
  normalized,

  /// Return decoded black/white module matrix as image data.
  /// Result size is (version*4 + 17)x(version*4 + 17) pixels.
  modules,

  /// Return the full image without change.
  full,
}

/// Formats for returning image data in [QrResultImageOptions].
enum QrResultImageFormat {
  /// Same logical pixel format as input where supported.
  source,

  /// 1 byte per pixel.
  grayscale,

  /// 4 bytes per pixel, RGBA order.
  rgba,

  /// 1 byte per pixel. `0` white, `1` black.
  /// Typically used with [QrResultImageMode.modules].
  binary,
}

/// Options for returning image data in [QrDecodeOptions].
class QrResultImageOptions {
  /// Creates image data options.
  const QrResultImageOptions({
    this.mode = QrResultImageMode.none,
    this.format = QrResultImageFormat.source,
    this.padding = 0,
    this.maxDimension,
  });

  /// Extraction mode.
  final QrResultImageMode mode;

  /// Pixel format.
  final QrResultImageFormat format;

  /// Padding in pixels to add around the crop area.
  final int padding;

  /// Maximum width or height of the returned image.
  final int? maxDimension;

  /// Returns a description of the first value that is not valid, or `null` if all the values are valid.
  ///
  /// The [padding] must not be negative, a [maxDimension] must be positive, and the [mode] must support the [format].
  String? get problem {
    if (padding < 0) return 'padding is $padding, but it must not be negative';
    if (maxDimension case final limit? when limit <= 0) return 'maxDimension is $limit, but it must be positive';
    if (!_supportsFormat(mode, format)) return 'the mode ${mode.name} does not support the format ${format.name}';
    return null;
  }

  static bool _supportsFormat(QrResultImageMode mode, QrResultImageFormat format) => switch (mode) {
    .none || .full => true,
    .crop => format != .binary,
    .normalized => format != .source,
    .modules => format == .grayscale || format == .binary,
  };
}

/// Options for QR code decoding.
class QrDecodeOptions {
  /// Creates decoding options.
  const QrDecodeOptions({
    this.resultImage = const QrResultImageOptions(),
    this.stopAtFirst = false,
    this.uniqueOnly = true,
  });

  /// Options for returning image data.
  final QrResultImageOptions resultImage;

  /// If `true`, `QrDecoder.decode` stops when it has one code. This is much faster if one code is sufficient.
  final bool stopAtFirst;

  /// If `true`, `QrDecoder.decode` returns only one code for each text. If `false`, it returns all the codes, so two
  /// labels with the same text give two results.
  final bool uniqueOnly;
}

/// The short form of [QrDecodeOptions.stopAtFirst] for `QrDecoder.decode`.
extension StopAtFirst on QrDecodeOptions {
  /// Returns the same options, with a [QrDecodeOptions.stopAtFirst] of `true`.
  QrDecodeOptions withStopAtFirst() => .new(resultImage: resultImage, stopAtFirst: true, uniqueOnly: uniqueOnly);
}
