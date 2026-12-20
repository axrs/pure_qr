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
  }) : assert(padding >= 0),
       assert(maxDimension == null || maxDimension > 0);

  /// Extraction mode.
  final QrResultImageMode mode;

  /// Pixel format.
  final QrResultImageFormat format;

  /// Padding in pixels to add around the crop area.
  final int padding;

  /// Maximum width or height of the returned image.
  final int? maxDimension;

  /// Checks the values and the combination of [mode] and [format].
  ///
  /// Throws an [ArgumentError] if one of them is not valid.
  void validate() {
    if (padding < 0) throw ArgumentError.value(padding, 'padding', 'must be >= 0');
    if (maxDimension case final limit? when limit <= 0) {
      throw ArgumentError.value(limit, 'maxDimension', 'must be > 0');
    }
    if (!_supportsFormat(mode, format)) {
      throw ArgumentError('The mode ${mode.name} does not support the format ${format.name}');
    }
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

  /// If `true`, `QrDecoder.decodeMulti` stops when it has one code. This is faster if one code is sufficient.
  final bool stopAtFirst;

  /// If `true`, `QrDecoder.decodeMulti` returns only one code for each text. If `false`, it returns all the codes, so two
  /// labels with the same text give two results.
  final bool uniqueOnly;
}
