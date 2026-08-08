import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:meta/meta.dart';
import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/debug.dart';
import 'package:pure_qr/src/gf.dart';
import 'package:pure_qr/src/info.dart';
import 'package:pure_qr/src/painter.dart';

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
class QrImage {
  /// Creates an image description over the raw pixel [data].
  const QrImage({
    required this.width,
    required this.height,
    required this.data,
    required this.format,
    int? bytesPerRow,
    int? pixelStride,
  }) : bytesPerRow =
           bytesPerRow ?? (format == ImageFormat.rgb ? width * 3 : (format == ImageFormat.rgba ? width * 4 : width)),
       pixelStride = pixelStride ?? (format == ImageFormat.rgb ? 3 : (format == ImageFormat.rgba ? 4 : 1));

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

  static int _defaultBytesPerRow(int width, ImageFormat format) {
    switch (format) {
      case .rgb:
        return width * 3;
      case .rgba:
        return width * 4;
      case .grayscale:
        return width;
    }
  }
}

/// Finder and alignment points returned by the detector.
typedef FinderPoints = (Pattern tl, Pattern tr, Pattern bl);

/// Represents a detected pattern (Finder or Alignment).
class Pattern {
  /// Creates a pattern centered at ([x], [y]) with the given [moduleSize].
  const Pattern({
    required this.x,
    required this.y,
    required this.moduleSize,
    this.count = 1,
  });

  /// Center x coordinate in image pixels.
  final double x;

  /// Center y coordinate in image pixels.
  final double y;

  /// Estimated module size in pixels.
  final double moduleSize;

  /// Number of scan-line confirmations merged into this pattern.
  final int count;

  /// Returns a new pattern combining this pattern with [other], weighting
  /// positions and module sizes by their confirmation [count]s.
  Pattern merge(Pattern other) {
    final combinedCount = count + other.count;
    return Pattern(
      x: (count * x + other.count * other.x) / combinedCount,
      y: (count * y + other.count * other.y) / combinedCount,
      moduleSize: (count * moduleSize + other.count * other.moduleSize) / combinedCount,
      count: combinedCount,
    );
  }

  /// Returns `true` if [other] likely describes the same pattern: centers
  /// within one module of each other and similar module sizes.
  bool equals(Pattern other) {
    if ((other.y - y).abs() <= other.moduleSize && (other.x - x).abs() <= other.moduleSize) {
      final diff = (other.moduleSize - moduleSize).abs();
      return diff <= 1.0 || diff <= moduleSize;
    }
    return false;
  }
}

/// A rectangle within an image, in pixels.
class QrRect {
  /// Creates a rectangle.
  const QrRect({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });

  /// Left edge in pixels.
  final int left;

  /// Top edge in pixels.
  final int top;

  /// Width in pixels.
  final int width;

  /// Height in pixels.
  final int height;

  /// Right edge in pixels.
  int get right => left + width;

  /// Bottom edge in pixels.
  int get bottom => top + height;

  @override
  String toString() => 'QrRect(left: $left, top: $top, width: $width, height: $height)';
}

/// Axis-aligned bounding box of a QR code within the source image, in pixels.
class QrBounds {
  /// Creates a bounding box from its edge coordinates.
  const QrBounds({
    required this.minX,
    required this.minY,
    required this.maxX,
    required this.maxY,
  });

  /// Left edge in pixels.
  final double minX;

  /// Top edge in pixels.
  final double minY;

  /// Right edge in pixels.
  final double maxX;

  /// Bottom edge in pixels.
  final double maxY;

  /// Width of the bounding box in pixels.
  double get width => maxX - minX;

  /// Height of the bounding box in pixels.
  double get height => maxY - minY;

  @override
  String toString() => 'QrBounds(minX: $minX, minY: $minY, maxX: $maxX, maxY: $maxY)';
}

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

  /// Validates the mode and format combination.
  void validate() {
    if (padding < 0) throw ArgumentError.value(padding, 'padding', 'must be >= 0');
    if (maxDimension != null && maxDimension! <= 0) {
      throw ArgumentError.value(maxDimension, 'maxDimension', 'must be > 0');
    }

    switch (mode) {
      case QrResultImageMode.none:
        break;
      case QrResultImageMode.crop:
        if (format == QrResultImageFormat.binary) {
          throw ArgumentError('QrResultImageMode.crop does not support QrResultImageFormat.binary');
        }
        break;
      case QrResultImageMode.normalized:
        if (format == QrResultImageFormat.source) {
          throw ArgumentError('QrResultImageMode.normalized does not support QrResultImageFormat.source');
        }
        break;
      case QrResultImageMode.modules:
        if (format == QrResultImageFormat.source || format == QrResultImageFormat.rgba) {
          throw ArgumentError('QrResultImageMode.modules does not support $format');
        }
        break;
      case QrResultImageMode.full:
        break;
    }
  }
}

/// Options for QR code decoding.
class QrDecodeOptions {
  /// Creates decoding options.
  const QrDecodeOptions({
    this.resultImage = const QrResultImageOptions(),
  });

  /// Options for returning image data.
  final QrResultImageOptions resultImage;
}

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

/// A decoded QR code: its payload plus location and code parameters.
class QrDecodeResult {
  /// Creates a decode result.
  const QrDecodeResult({
    required this.text,
    required this.bounds,
    required this.points,
    required this.version,
    required this.size,
    required this.ecc,
    required this.mask,
    required this.moduleSize,
    this.resultImage,
  });

  /// Decoded payload.
  final String text;

  /// Bounding box of the code within the source image, in pixels.
  final QrBounds bounds;

  /// Detected pattern centers in image coordinates:
  /// top-left, top-right, bottom-right, bottom-left.
  final List<Pattern> points;

  /// QR code version (1..40).
  final int version;

  /// Code size in modules per side.
  final int size;

  /// Error correction level.
  final ErrorCorrection ecc;

  /// Mask pattern index (0..7).
  final int mask;

  /// Estimated module size in pixels.
  final double moduleSize;

  /// Optional extracted image data.
  final QrResultImage? resultImage;

  @override
  String toString() =>
      'QrDecodeResult(text: $text, bounds: $bounds, version: $version, '
      'size: $size, ecc: $ecc, mask: $mask, moduleSize: $moduleSize, '
      'resultImage: ${resultImage != null ? 'present' : 'null'})';
}

/// Reusable state for QR decoding, reducing memory pressure by pooling large
/// buffers.
///
/// An instance should be used by a single thread/isolate and is not
/// thread-safe.
class QrDecoderState {
  /// Creates a new [QrDecoderState].
  QrDecoderState();

  Uint8List _brightness = Uint8List(0);
  Uint32List _blockState = Uint32List(0);
  final Bitmap _binarized = Bitmap(width: 1, height: 1);
  final Bitmap _sampled = Bitmap(width: 1, height: 1);
  final Int32List _runs = Int32List(5);
  final List<Pattern> _finderCandidates = [];

  /// Resizes [buffer] to [size] if it's currently smaller, returning the
  /// (possibly new) buffer.
  T _ensureSize<T extends TypedData>(T buffer, int size, T Function(int) create) {
    if (buffer.lengthInBytes < size) {
      return create(size);
    }
    return buffer;
  }

  /// Clears internal pattern lists to prepare for a new detection pass.
  void _clearPatterns() {
    _finderCandidates.clear();
    _runs.fillRange(0, _runs.length, 0);
  }

  /// Internal testing access to the brightness buffer.
  @visibleForTesting
  Uint8List get instanceBrightness => _brightness;
}

/// Core binarization and grayscale logic.
class Binarizer {
  /// Side length in pixels of the blocks used for adaptive thresholding.
  static const int grayscaleBlockSize = 8;

  /// Minimum brightness range within a block for it to be considered to
  /// contain both black and white pixels.
  static const int grayscaleRange = 24;

  /// Lookup table: sum of the two bytes packed in a 16-bit index.
  static final Uint16List sum16 = Uint16List(1 << 16);

  /// Lookup table: minimum of the two bytes packed in a 16-bit index.
  static final Uint8List min16 = Uint8List(1 << 16);

  /// Lookup table: maximum of the two bytes packed in a 16-bit index.
  static final Uint8List max16 = Uint8List(1 << 16);

  static bool _lutsInitialized = false;

  /// Initializes [sum16], [min16], and [max16]; a no-op after the first
  /// call.
  static void initLuts() {
    if (_lutsInitialized) return;
    for (var i = 0; i < sum16.length; i++) {
      final lo = i & 0xff;
      final hi = (i >> 8) & 0xff;
      sum16[i] = lo + hi;
      min16[i] = lo < hi ? lo : hi;
      max16[i] = lo > hi ? lo : hi;
    }
    _lutsInitialized = true;
  }

  static int _cap(int value, {int? min, int? max}) {
    var res = value;
    if (max != null && res > max) res = max;
    if (min != null && res < min) res = min;
    return res;
  }

  /// Converts [image] to a monochrome [Bitmap] using brightness conversion
  /// followed by block-based adaptive thresholding.
  ///
  /// Throws an [Exception] if the image data is shorter than expected or
  /// the image is too small to binarize.
  static Bitmap toBitmap(QrImage image, {QrDecoderState? state}) {
    qrLog(() => 'Binarizer.toBitmap(size: ${image.width}x${image.height})');
    final width = image.width;
    final height = image.height;
    final data = image.data;
    final bytesPerPixel = image.bytesPerPixel;
    final pixelStride = image.pixelStride;
    final bytesPerRow = image.bytesPerRow;
    final pixLen = height * width;

    if (data.length < (height - 1) * bytesPerRow + width * pixelStride) {
      throw Exception('toBitmap: image data length (${data.length}) is less than expected');
    }

    initLuts();
    Uint8List brightness;
    if (state != null) {
      state._brightness = state._ensureSize(state._brightness, pixLen, (s) => Uint8List(s));
      brightness = state._brightness;
    } else {
      brightness = Uint8List(pixLen);
    }

    if (image.format == .rgba && pixelStride == 4 && (bytesPerRow == width * 4)) {
      if ((data.offsetInBytes & 3) == 0) {
        final pixels = Uint32List.view(data.buffer, data.offsetInBytes, pixLen);
        final bright32 = Uint32List.view(brightness.buffer, brightness.offsetInBytes, brightness.length >> 2);
        final n4 = pixels.length & ~3;
        for (var i = 0, j = 0; i < n4; i += 4, j++) {
          final v0 = pixels[i];
          final v1 = pixels[i + 1];
          final v2 = pixels[i + 2];
          final v3 = pixels[i + 3];
          // RGBA words are little-endian in TypedData usually, (r + 2*g + b) / 4
          final b0 = ((v0 & 0xff) + (((v0 >> 8) & 0xff) << 1) + ((v0 >> 16) & 0xff)) >> 2;
          final b1 = ((v1 & 0xff) + (((v1 >> 8) & 0xff) << 1) + ((v1 >> 16) & 0xff)) >> 2;
          final b2 = ((v2 & 0xff) + (((v2 >> 8) & 0xff) << 1) + ((v2 >> 16) & 0xff)) >> 2;
          final b3 = ((v3 & 0xff) + (((v3 >> 8) & 0xff) << 1) + ((v3 >> 16) & 0xff)) >> 2;
          bright32[j] = b0 | (b1 << 8) | (b2 << 16) | (b3 << 24);
        }
        for (var i = n4; i < pixels.length; i++) {
          final v = pixels[i];
          brightness[i] = ((v & 0xff) + (((v >> 8) & 0xff) << 1) + ((v >> 16) & 0xff)) >> 2;
        }
      } else {
        // Fallback for unaligned RGBA
        for (var i = 0, j = 0; i < data.length; i += 4) {
          final r = data[i];
          final g = data[i + 1];
          final b = data[i + 2];
          brightness[j++] = ((r + 2 * g + b) >> 2) & 0xff;
        }
      }
    } else if (image.format == .grayscale && pixelStride == 1 && bytesPerRow == width) {
      brightness.setAll(0, data);
    } else {
      var j = 0;
      for (var y = 0; y < height; y++) {
        final rowOffset = y * bytesPerRow;
        for (var x = 0; x < width; x++) {
          final i = rowOffset + x * pixelStride;
          if (image.format == .grayscale) {
            brightness[j++] = data[i];
          } else {
            final r = data[i];
            final g = data[i + 1];
            final b = data[i + 2];
            brightness[j++] = ((r + 2 * g + b) >> 2) & 0xff;
          }
        }
      }
    }

    var spreadSum = 0;
    var spreadCnt = 0;
    final spreadStep = 16;
    for (var y = 0; y < height; y += spreadStep) {
      final rowOffset = y * bytesPerRow;
      for (var x = 0; x < width; x += spreadStep) {
        final i = rowOffset + x * pixelStride;
        if (image.format == .grayscale) {
          spreadSum += 0; // Grayscale has no chroma spread in this sense
        } else {
          final r = data[i];
          final g = data[i + 1];
          final b = data[i + 2];
          final hi = math.max(r, math.max(g, b));
          final lo = math.min(r, math.min(g, b));
          spreadSum += hi - lo;
        }
        spreadCnt++;
      }
    }
    final spreadMean = spreadSum / spreadCnt;

    const block = grayscaleBlockSize;
    if (width < block * 5 || height < block * 5) throw Exception('image too small');
    final bWidth = (width + block - 1) ~/ block;
    final bHeight = (height + block - 1) ~/ block;
    final maxY = height - block;
    final maxX = width - block;
    final blockLen = bWidth * bHeight;
    Uint32List blockState;
    if (state != null) {
      state._blockState = state._ensureSize(state._blockState, blockLen * 4, (s) => Uint32List(s ~/ 4));
      blockState = state._blockState;
    } else {
      blockState = Uint32List(blockLen);
    }

    var hiRangeCnt = 0;
    var veryLowCnt = 0;
    var statStride = width;
    Uint32List stat32;

    if ((width & 3) != 0) {
      final padW = (width + 3) & ~3;
      final padLen = padW * height;
      final brightPad = Uint8List(padLen);
      for (var y = 0; y < height; y++) {
        final src = y * width;
        final dst = y * padW;
        brightPad.setRange(dst, dst + width, brightness.sublist(src, src + width));
      }
      statStride = padW;
      stat32 = Uint32List.view(brightPad.buffer, brightPad.offsetInBytes, (padW * height) >> 2);
    } else {
      stat32 = Uint32List.view(brightness.buffer, brightness.offsetInBytes, brightness.length >> 2);
    }

    for (var y = 0; y < bHeight; y++) {
      final yPos = _cap(y * block, min: 0, max: maxY);
      for (var x = 0; x < bWidth; x++) {
        final xPos = _cap(x * block, min: 0, max: maxX);
        var sum = 0;
        var min = 0xff;
        var max = 0;

        if ((xPos & 3) == 0) {
          for (var yy = 0, pos = yPos * statStride + xPos; yy < block; yy++, pos += statStride) {
            final p = pos >> 2;
            final w0 = stat32[p];
            final w1 = stat32[p + 1];
            final a0 = w0 & 0xffff;
            final a1 = (w0 >> 16) & 0xffff;
            final b0 = w1 & 0xffff;
            final b1 = (w1 >> 16) & 0xffff;
            sum += sum16[a0] + sum16[a1] + sum16[b0] + sum16[b1];
            final min0 = min16[a0];
            final min1 = min16[a1];
            final min2 = min16[b0];
            final min3 = min16[b1];
            if (min0 < min) min = min0;
            if (min1 < min) min = min1;
            if (min2 < min) min = min2;
            if (min3 < min) min = min3;
            final max0 = max16[a0];
            final max1 = max16[a1];
            final max2 = max16[b0];
            final max3 = max16[b1];
            if (max0 > max) max = max0;
            if (max1 > max) max = max1;
            if (max2 > max) max = max2;
            if (max3 > max) max = max3;
          }
        } else {
          for (var yy = 0, pos = yPos * width + xPos; yy < block; yy++, pos += width) {
            for (var xx = 0; xx < block; xx++) {
              final pixel = brightness[pos + xx];
              sum += pixel;
              if (pixel < min) min = pixel;
              if (pixel > max) max = pixel;
            }
          }
        }

        final bIdx = bWidth * y + x;
        final range = max - min;
        var average = sum >> 6;
        if (range <= grayscaleRange) {
          average = min ~/ 2;
          if (y > 0 && x > 0) {
            final neighborNumerator =
                (blockState[bWidth * (y - 1) + x] & 0xff) +
                2 * (blockState[bWidth * y + (x - 1)] & 0xff) +
                (blockState[bWidth * (y - 1) + (x - 1)] & 0xff);
            if (min * 4 < neighborNumerator) average = neighborNumerator ~/ 4;
          }
        }
        blockState[bIdx] = (average & 0xff) | (min << 8) | (max << 16);
        if (range > 40 && average < 224) hiRangeCnt++;
        if (range <= 10) veryLowCnt++;
      }
    }

    final hiRangeFrac = hiRangeCnt / blockLen;
    final veryLowFrac = veryLowCnt / blockLen;
    final spotBias =
        veryLowFrac > 0.55 && veryLowFrac < 0.66 && hiRangeFrac < 0.02 && spreadMean > 10 && spreadMean < 20 ? -1 : 0;
    final useVarField = veryLowFrac < 0.62 || spreadMean > 30;
    final iWidth = bWidth + 1;
    final iHeight = bHeight + 1;
    final integLen = iHeight * iWidth;
    final integ = Uint32List(integLen);
    final integSqr = useVarField ? Float32List(integLen) : null;

    for (var y = 0; y < bHeight; y++) {
      var rowSum = 0;
      var rowSq = 0.0;
      final bRow = y * bWidth;
      final iRow = (y + 1) * iWidth;
      final iPrev = y * iWidth;
      for (var x = 0; x < bWidth; x++) {
        final v = blockState[bRow + x] & 0xff;
        rowSum += v;
        if (integSqr != null) rowSq += v * v;
        integ[iRow + x + 1] = integ[iPrev + x + 1] + rowSum;
        if (integSqr != null) integSqr[iRow + x + 1] = integSqr[iPrev + x + 1] + rowSq;
      }
    }

    final matrix = state?._binarized;
    if (matrix != null) {
      matrix.reset(width: width, height: height);
    }
    final actualMatrix = matrix ?? Bitmap(width: width, height: height);
    final mWords = actualMatrix.wordsPerRow;
    final mVal = actualMatrix.valueWords;
    final mDef = actualMatrix.definedWords;

    // ORs an 8-pixel [bits] byte into the packed bitmap at ([px], [py]).
    // Only dark (true) pixels are written, so overlapping blocks are safe.
    void orByte(int px, int py, int bits) {
      if (bits == 0) return;
      final wi = py * mWords + (px >> 5);
      final sh = px & 31;
      final lo = (bits << sh) & 0xFFFFFFFF;
      mVal[wi] |= lo;
      mDef[wi] |= lo;
      if (sh > 24) {
        final hi = bits >> (32 - sh);
        mVal[wi + 1] |= hi;
        mDef[wi + 1] |= hi;
      }
    }

    const rad = 2;
    const win = rad * 2 + 1;
    const area = win * win;

    for (var y = 0; y < bHeight; y++) {
      final yPos = _cap(y * block, min: 0, max: maxY);
      final top = _cap(y, min: rad, max: bHeight - rad - 1);
      final y0 = top - rad;
      final y1 = top + rad;
      final r0 = y0 * iWidth;
      final r1 = (y1 + 1) * iWidth;

      for (var x = 0; x < bWidth; x++) {
        final xPos = _cap(x * block, min: 0, max: maxX);
        final left = _cap(x, min: rad, max: bWidth - rad - 1);
        final x0 = left - rad;
        final x1 = left + rad;

        final sum = integ[r1 + (x1 + 1)] - integ[r0 + (x1 + 1)] - integ[r1 + x0] + integ[r0 + x0];
        final average = sum ~/ area;
        var cut = average;

        final bIdx = bWidth * y + x;
        final blk = blockState[bIdx];
        final blockAvg = blk & 0xff;
        final min = (blk >> 8) & 0xff;
        final max = (blk >> 16) & 0xff;
        final range = max - min;

        if (average < min) continue;
        if (average >= max) {
          for (var yy = 0; yy < block; yy++) {
            orByte(xPos, yPos + yy, 0xff);
          }
          continue;
        }

        var localAdj = (blockAvg - average) >> 4;
        if (localAdj < 0) localAdj = 0;
        if (localAdj > 1) localAdj = 1;

        var chromaAdj = 0;
        if (range > 6 && average > 48 && average < 232) {
          final spreadBoost = spreadMean > 8 ? spreadMean - 8 : 0;
          final mid = 128 - (average - 128).abs();
          chromaAdj = ((spreadBoost * (range - 6) * mid) / 2200000).toInt();
          if (chromaAdj > 1) chromaAdj = 1;
        }

        var varAdj = 0;
        if (integSqr != null && range >= 6 && range <= 128) {
          final sq = integSqr[r1 + (x1 + 1)] - integSqr[r0 + (x1 + 1)] - integSqr[r1 + x0] + integSqr[r0 + x0];
          final meanSq = sq / area;
          var variance = meanSq - average * average;
          if (variance < 0) variance = 0;
          final gap = average - min;
          final num = gap * (variance - 196);
          final den = (variance + 832) * 9;
          varAdj = (num / den).toInt();
          if (varAdj < -1) varAdj = -1;
          if (varAdj > 4) varAdj = 4;
        }

        cut = average + localAdj + chromaAdj + varAdj;
        if (spreadMean > 10 && range >= 8 && range <= 96 && average > min + 8 && average < 192) cut++;
        if (veryLowFrac > 0.68 && veryLowFrac < 0.86 && range >= 6 && range <= 20 && average < 196) cut++;
        cut += spotBias;

        if (cut < min) cut = min;
        if (cut > max) cut = max;

        for (var yy = 0; yy < block; yy++) {
          final pos = (yPos + yy) * width + xPos;
          var bits = 0;
          for (var xx = 0; xx < block; xx++) {
            if (brightness[pos + xx] <= cut) bits |= 1 << xx;
          }
          orByte(xPos, yPos + yy, bits);
        }
      }
    }
    return actualMatrix;
  }
}

/// Pattern detection logic.
class Detector {
  /// Allowed run-length variance factor for horizontal/vertical checks
  /// (variance = moduleSize / factor).
  static const double patternVariance = 2;

  /// Allowed run-length variance factor for diagonal checks, which are
  /// noisier than axis-aligned ones.
  static const double patternVarianceDiagonal = 1.333;

  /// Minimum scan-line confirmations for a finder candidate to be trusted.
  static const int patternMinConfirmations = 2;

  /// Number of rows skipped between scan lines during detection.
  static const int detectMinRowSkip = 3;

  static double _distance2(double x1, double y1, double x2, double y2) {
    final dx = x1 - x2;
    final dy = y1 - y2;
    return dx * dx + dy * dy;
  }

  static double _distance(double x1, double y1, double x2, double y2) {
    return math.sqrt(_distance2(x1, y1, x2, y2));
  }

  /// Returns `true` if the measured [runs] match the expected [pattern]
  /// ratios for the given [moduleSize], within the variance allowed by
  /// [varianceFactor].
  static bool checkPatternSize({
    required Int32List runs,
    required List<int> pattern,
    required double moduleSize,
    double varianceFactor = patternVariance,
  }) {
    final variance = moduleSize / varianceFactor;
    for (var i = 0; i < runs.length; i++) {
      if ((pattern[i] * moduleSize - runs[i]).abs() >= pattern[i] * variance) {
        return false;
      }
    }
    return true;
  }

  /// Adds a pattern candidate centered at ([x], [y]) to [out], merging it
  /// with an existing equal candidate when possible.
  ///
  /// The module size is derived from the measured [totalSize] divided by
  /// the pattern's nominal width in modules ([patternTotalSize]).
  static void addPattern({
    required List<Pattern> out,
    required double x,
    required double y,
    required double totalSize,
    required int patternTotalSize,
  }) {
    final moduleSize = totalSize / patternTotalSize;
    final cur = Pattern(x: x, y: y, moduleSize: moduleSize);
    for (var i = 0; i < out.length; i++) {
      if (out[i].equals(cur)) {
        out[i] = out[i].merge(cur);
        return;
      }
    }
    out.add(cur);
  }

  /// Returns the coordinate of the center of run [centerIdx], given the
  /// measured [runs] and the coordinate [end] just past the last run.
  static double toCenter({
    required Int32List runs,
    required int end,
    required int centerIdx,
  }) {
    var res = end.toDouble();
    for (var i = runs.length - 1; i > centerIdx; i--) {
      res -= runs[i];
    }
    return res -= runs[centerIdx] / 2.0;
  }

  /// Verifies that [pattern] is crossed when walking from
  /// ([centerX], [centerY]) in direction ([incrX], [incrY]) and its
  /// opposite, accumulating run lengths into [runs].
  ///
  /// Non-center runs longer than [maxCount] abort the check. Returns the
  /// coordinate offset just past the last run, or 0 if the pattern does
  /// not match.
  static int checkPattern({
    required Bitmap bm,
    required Int32List runs,
    required int centerX,
    required int centerY,
    required int incrX,
    required int incrY,
    required List<bool> pattern,
    int? maxCount,
  }) {
    final centerIdx = pattern.length ~/ 2;
    var j = 0;
    var curX = centerX;
    var curY = centerY;

    bool check(int p, int stepX, int stepY) {
      while (bm.isInside(x: curX, y: curY) && bm.get(x: curX, y: curY) == pattern[p]) {
        runs[p]++;
        j++;
        curX += stepX;
        curY += stepY;
      }
      if (runs[p] == 0) return true;
      final isCenter = p == centerIdx;
      // For non-center runs, check if they exceed maxCount (3:1 ratio logic)
      if (maxCount != null && !isCenter && runs[p] > maxCount) return true;
      return false;
    }

    // Check backwards from center
    for (var p = centerIdx; p >= 0; p--) {
      if (check(p, -incrX, -incrY)) return 0;
    }

    // Reset to center for forward check
    // ignore: avoid-unused-assignment
    curX = centerX + incrX;
    // Reset to center for forward check
    // ignore: avoid-unused-assignment
    curY = centerY + incrY;
    j = 1; // start from 1 as we already counted center pixel once? Actually TS j starts at 0 then resets to 1.

    for (var p = centerIdx; p < pattern.length; p++) {
      if (check(p, incrX, incrY)) return 0;
    }
    return j;
  }

  /// Scans row [y] between [xStart] and [xEnd] for run sequences matching
  /// [pattern], invoking [fn] with the measured runs and the position just
  /// past them.
  ///
  /// When [fn] returns `true` the run state is reset; otherwise the runs
  /// are shifted by two so overlapping candidates are still found.
  static void scanLine({
    required Bitmap bm,
    required int y,
    required int xStart,
    required int xEnd,
    required List<bool> pattern,
    required List<int> patternSize,
    required bool Function(Int32List runs, int x) fn,
  }) {
    final runs = Int32List(pattern.length);
    final width = bm.width;

    bool bitAt(int x) => bm.get(x: x, y: y);

    // Word-level run scanning: measures runs 32 pixels at a time.
    int runLen(int x, bool want) => bm.scanRun(x: x, y: y, xEnd: xEnd, v: want);

    var pos = 0;
    var x = xStart;
    if (xStart > 0) x += runLen(x, pattern[0]);

    for (; x < xEnd; x++) {
      final cur = bitAt(x);
      if (cur == pattern[pos]) {
        final n = runLen(x, cur);
        runs[pos] += n;
        x += n - 1;
        if (x != width - 1) continue;
        x++;
      }

      if (pos != pattern.length - 1) {
        runs[++pos]++;
        continue;
      }

      final found = fn(runs, x);
      if (found) {
        pos = 0;
        runs.fillRange(0, runs.length, 0);
      } else {
        // shift by 2
        for (var i = 0; i < runs.length - 2; i++) {
          runs[i] = runs[i + 2];
        }
        for (var i = runs.length - 2; i < runs.length; i++) {
          runs[i] = 0;
        }
        pos = runs.length - 2;
        runs[pos]++;
      }
    }
  }

  /// Scans the bitmap for finder pattern candidates.
  ///
  /// When [exhaustive] is true, the scan samples every [detectMinRowSkip]
  /// rows and never terminates early, so candidates from every QR code in
  /// the image are collected. Otherwise the faster single-code heuristics
  /// (row jumping and early exit once a confident trio exists) are used.
  static List<Pattern> collectFinderCandidates(Bitmap bm, {bool exhaustive = false, QrDecoderState? state}) {
    Int32List runs;
    List<Pattern> found;
    if (state != null) {
      state._clearPatterns();
      runs = state._runs;
      found = state._finderCandidates;
    } else {
      runs = Int32List(5);
      found = <Pattern>[];
    }
    const finderPattern = [true, false, true, false, true];
    const finderPatternSize = [1, 1, 3, 1, 1];
    const finderTotalSize = 7;

    bool checkRuns(Int32List runs, {double variance = patternVariance}) {
      var total = 0;
      for (final r in runs) {
        total += r;
      }
      if (total < finderTotalSize) return false;
      final moduleSize = total / finderTotalSize;
      return checkPatternSize(
        runs: runs,
        pattern: finderPatternSize,
        moduleSize: moduleSize,
        varianceFactor: variance,
      );
    }

    double? checkLine({
      required int centerX,
      required int centerY,
      required int maxCount,
      required int total,
      required int incrX,
      required int incrY,
    }) {
      final runs = Int32List(5);
      final j = checkPattern(
        bm: bm,
        runs: runs,
        centerX: centerX,
        centerY: centerY,
        incrX: incrX,
        incrY: incrY,
        pattern: finderPattern,
        maxCount: maxCount,
      );
      if (j == 0) return null;
      var runsTotal = 0;
      for (final r in runs) {
        runsTotal += r;
      }
      if (5 * (runsTotal - total).abs() >= 2 * total) return null;
      if (checkRuns(runs)) return toCenter(runs: runs, end: j, centerIdx: 2);
      return null;
    }

    bool check(Int32List runs, int y, int xEnd) {
      if (!checkRuns(runs)) return false;
      var total = 0;
      for (final r in runs) {
        total += r;
      }
      final x = toCenter(runs: runs, end: xEnd, centerIdx: 2);

      // Vertical
      final vy = checkLine(
        centerX: x.toInt(),
        centerY: y,
        maxCount: runs[2],
        total: total,
        incrX: 0,
        incrY: 1,
      );
      if (vy == null) return false;
      final actualY = vy + y;

      // Horizontal
      final hx = checkLine(
        centerX: x.toInt(),
        centerY: actualY.toInt(),
        maxCount: runs[2],
        total: total,
        incrX: 1,
        incrY: 0,
      );
      if (hx == null) return false;
      final actualX = hx + x.toInt();

      // Diagonal
      final dRuns = Int32List(5);
      final dj = checkPattern(
        bm: bm,
        runs: dRuns,
        centerX: actualX.toInt(),
        centerY: actualY.toInt(),
        incrX: 1,
        incrY: 1,
        pattern: finderPattern,
      );
      if (dj == 0) return false;
      if (!checkRuns(dRuns, variance: patternVarianceDiagonal)) return false;

      addPattern(
        out: found,
        x: actualX,
        y: actualY,
        totalSize: total.toDouble(),
        patternTotalSize: finderTotalSize,
      );
      return true;
    }

    var skipped = false;
    var ySkip = exhaustive ? detectMinRowSkip : Binarizer._cap((3 * bm.height) ~/ (4 * 97), min: detectMinRowSkip);
    var done = false;

    for (var y = ySkip - 1; y < bm.height && !done; y += ySkip) {
      scanLine(
        bm: bm,
        y: y,
        xStart: 0,
        xEnd: bm.width,
        pattern: finderPattern,
        patternSize: finderPatternSize,
        fn: (runs, x) {
          if (!check(runs, y, x)) return false;
          ySkip = 2;
          if (exhaustive) return true;
          if (skipped) {
            var count = 0;
            var totalModuleSize = 0.0;
            for (final p in found) {
              if (p.count < patternMinConfirmations) continue;
              count++;
              totalModuleSize += p.moduleSize;
            }
            if (count < 3) return true;
            final average = totalModuleSize / found.length;
            var deviation = 0.0;
            for (final p in found) {
              deviation += (p.moduleSize - average).abs();
            }
            if (deviation <= 0.05 * totalModuleSize) {
              done = true;
              return true;
            }
          } else if (found.length > 1) {
            final q = found.where((p) => p.count >= patternMinConfirmations).toList();
            if (q.length < 2) return true;
            skipped = true;
            final d = ((q[0].x - q[1].x).abs() - (q[0].y - q[1].y).abs()).abs() ~/ 2;
            if (d <= runs[2] + ySkip) return true;
            y += d - runs[2] - ySkip;
            return true;
          }
          return true;
        },
      );
    }

    return found;
  }

  /// Finds the three finder patterns of a single QR code in [bm] and
  /// returns them ordered as (top-left, top-right, bottom-left).
  ///
  /// Candidates are collected via [collectFinderCandidates] (optionally
  /// [exhaustive]) and the most equilateral right-triangle trio is chosen;
  /// when [strict] is `true`, trios must also pass [isValidTrio].
  ///
  /// Throws an [Exception] if fewer than three candidates exist or no
  /// valid trio is found.
  static FinderPoints findFinder(Bitmap bm, {bool exhaustive = false, bool strict = true, QrDecoderState? state}) {
    final found = collectFinderCandidates(bm, exhaustive: exhaustive, state: state);
    if (found.length < 3) {
      qrLog(() => 'Detector.findFinder: only found ${found.length} finder pattern candidates (need 3)');
      throw Exception('Finder: len(found) = ${found.length}');
    }

    qrLogVerbose('Detector.findFinder: found ${found.length} candidates, searching for best trio');
    found.sort((i, j) => i.moduleSize.compareTo(j.moduleSize));

    var bestScore = double.infinity;
    List<Pattern>? bestP;

    for (var i = 0; i < found.length - 2; i++) {
      final fi = found[i];
      for (var j = i + 1; j < found.length - 1; j++) {
        final fj = found[j];
        final square0 = _distance2(fi.x, fi.y, fj.x, fj.y);
        for (var k = j + 1; k < found.length; k++) {
          final fk = found[k];
          if (fk.moduleSize > fi.moduleSize * 1.4) continue;
          if (strict && !isValidTrio(p0: fi, p1: fj, p2: fk)) continue;
          final arr = [square0, _distance2(fj.x, fj.y, fk.x, fk.y), _distance2(fi.x, fi.y, fk.x, fk.y)]..sort();
          final a = arr[0];
          final b = arr[1];
          final c = arr[2];
          final score = (c - 2 * b).abs() + (c - 2 * a).abs();
          if (score < bestScore) {
            bestScore = score;
            bestP = [fi, fj, fk];
          }
        }
      }
    }

    if (bestP == null) {
      qrLog(() => 'Detector.findFinder: could not find a valid finder pattern trio among ${found.length} candidates');
      throw Exception('cannot find finder');
    }

    qrLog(() => 'Detector.findFinder: identified best trio with score $bestScore');

    return orderTrio(p0: bestP[0], p1: bestP[1], p2: bestP[2]);
  }

  /// Orders three finder patterns into (top-left, top-right, bottom-left).
  static FinderPoints orderTrio({
    required Pattern p0,
    required Pattern p1,
    required Pattern p2,
  }) {
    final d01 = _distance(p0.x, p0.y, p1.x, p1.y);
    final d12 = _distance(p1.x, p1.y, p2.x, p2.y);
    final d02 = _distance(p0.x, p0.y, p2.x, p2.y);

    Pattern tl;
    Pattern bl;
    Pattern tr;
    if (d12 >= d01 && d12 >= d02) {
      tl = p0;
      bl = p1;
      tr = p2;
    } else if (d02 >= d12 && d02 >= d01) {
      tl = p1;
      bl = p0;
      tr = p2;
    } else {
      tl = p2;
      bl = p0;
      tr = p1;
    }

    // If cross product is negative -> flip points
    if ((tr.x - tl.x) * (bl.y - tl.y) - (tr.y - tl.y) * (bl.x - tl.x) < 0.0) {
      final temp = bl;
      bl = tr;
      tr = temp;
    }

    return (tl, tr, bl);
  }

  /// Checks whether three finder patterns can belong to the same QR code.
  ///
  /// Finder patterns of a single code form a right-angle isosceles triangle:
  /// the two shorter sides are equal and the hypotenuse is ~sqrt(2) longer.
  /// Module sizes must also be similar and the side length must fit within
  /// the largest supported QR version.
  static bool isValidTrio({
    required Pattern p0,
    required Pattern p1,
    required Pattern p2,
  }) {
    final distances = [
      _distance(p0.x, p0.y, p1.x, p1.y),
      _distance(p1.x, p1.y, p2.x, p2.y),
      _distance(p0.x, p0.y, p2.x, p2.y),
    ]..sort();
    final shorter1 = distances[0];
    final shorter2 = distances[1];
    final hypotenuse = distances[2];

    // The two shorter sides should be approximately equal (within 20%)
    if ((shorter1 - shorter2).abs() > shorter1 * 0.2) return false;

    // The hypotenuse should be approximately sqrt(2) times the shorter sides (within 20%)
    final expectedHypotenuse = shorter1 * math.sqrt2;
    if ((hypotenuse - expectedHypotenuse).abs() > expectedHypotenuse * 0.2) return false;

    // Module sizes must be similar (within 50%)
    final sizes = [p0.moduleSize, p1.moduleSize, p2.moduleSize]..sort();
    if (sizes[2] > sizes[0] * 1.5) return false;

    // A version-40 code spans 177 modules, so the distance between finder
    // centers can be at most 170 modules (plus margin for estimation error).
    final avgModuleSize = (sizes[0] + sizes[1] + sizes[2]) / 3.0;
    if (shorter1 / avgModuleSize > 180.0) return false;

    return true;
  }

  /// Finds finder pattern trios for every QR code candidate in the bitmap.
  ///
  /// Candidates are collected exhaustively, sorted by confirmation count,
  /// and greedily grouped into geometrically valid trios. When [validate]
  /// is provided, a trio is only accepted (and its patterns consumed) if
  /// the callback confirms it — this rejects cross-code trios that happen
  /// to be geometrically plausible. Returns an empty list when no valid
  /// trio exists.
  static List<FinderPoints> findFinderMulti(
    Bitmap bm, {
    bool Function(FinderPoints trio)? validate,
  }) {
    final found = collectFinderCandidates(bm, exhaustive: true);
    qrLog(() => 'Detector.findFinderMulti: found ${found.length} candidates');
    if (found.length < 3) return [];

    // Most confirmed candidates first, so real finder patterns are grouped
    // before noise-induced ones.
    found.sort((a, b) => b.count.compareTo(a.count));

    final used = List<bool>.filled(found.length, false);
    final results = <FinderPoints>[];

    for (var i = 0; i < found.length - 2; i++) {
      if (used[i]) continue;
      for (var j = i + 1; j < found.length - 1 && !used[i]; j++) {
        if (used[j]) continue;
        for (var k = j + 1; k < found.length; k++) {
          if (used[k]) continue;
          if (!isValidTrio(p0: found[i], p1: found[j], p2: found[k])) continue;
          final trio = orderTrio(p0: found[i], p1: found[j], p2: found[k]);
          if (validate != null && !validate(trio)) continue;
          results.add(trio);
          used[i] = true;
          used[j] = true;
          used[k] = true;
          break;
        }
      }
    }

    qrLog(() => 'Detector.findFinderMulti: grouped ${results.length} trios');
    return results;
  }

  /// Finds the alignment pattern near the estimated position [est],
  /// searching within [allowanceFactor] module sizes of it.
  ///
  /// Throws an [Exception] if the search area is too small or no
  /// alignment pattern is found.
  static Pattern findAlignment({
    required Bitmap bm,
    required Pattern est,
    required double allowanceFactor,
  }) {
    final moduleSize = est.moduleSize;
    final allowance = (allowanceFactor * moduleSize).toInt();
    final leftX = Binarizer._cap((est.x - allowance).toInt(), min: 0);
    final rightX = Binarizer._cap((est.x + allowance).toInt(), max: bm.width - 1);
    final topY = Binarizer._cap((est.y - allowance).toInt(), min: 0);
    final bottomY = Binarizer._cap((est.y + allowance).toInt(), max: bm.height - 1);

    final xRange = rightX - leftX;
    final yRange = bottomY - topY;

    if (xRange < moduleSize * 3 || yRange < moduleSize * 3) {
      throw Exception('Alignment search area too small');
    }

    final found = <Pattern>[];
    const alignmentPattern = [false, true, false];
    const alignmentPatternSize = [1, 1, 1];
    const alignmentTotalSize = 3;

    final middleY = topY + (bottomY - topY) ~/ 2;
    final height = bottomY - topY + 1;

    for (var yGen = 0; yGen < height; yGen++) {
      final diff = (yGen + 1) ~/ 2;
      final y = middleY + (yGen % 2 != 0 ? -diff : diff);

      scanLine(
        bm: bm,
        y: y,
        xStart: leftX,
        xEnd: rightX + 1,
        pattern: alignmentPattern,
        patternSize: alignmentPatternSize,
        fn: (runs, x) {
          if (!checkPatternSize(
            runs: runs,
            pattern: alignmentPatternSize,
            moduleSize: moduleSize,
          )) {
            return false;
          }

          final total = runs[0] + runs[1] + runs[2];
          final xx = toCenter(runs: runs, end: x, centerIdx: 1);

          // Vertical check
          final vRuns = Int32List(3);
          final vj = checkPattern(
            bm: bm,
            runs: vRuns,
            centerX: xx.toInt(),
            centerY: y,
            incrX: 0,
            incrY: 1,
            pattern: alignmentPattern,
            maxCount: 2 * runs[1],
          );
          if (vj == 0) return false;

          final vTotal = vRuns[0] + vRuns[1] + vRuns[2];
          if (5 * (vTotal - total).abs() >= 2 * total) return false;
          if (!checkPatternSize(
            runs: vRuns,
            pattern: alignmentPatternSize,
            moduleSize: moduleSize,
          )) {
            return false;
          }

          final yy = toCenter(runs: vRuns, end: vj + y, centerIdx: 1);
          addPattern(
            out: found,
            x: xx,
            y: yy,
            totalSize: total.toDouble(),
            patternTotalSize: alignmentTotalSize,
          );
          return true;
        },
      );
      if (found.isNotEmpty) return found[0];
    }
    throw Exception('Alignment pattern not found');
  }

  static double _single({
    required Bitmap bm,
    required double fromX,
    required double fromY,
    required double toX,
    required double toY,
  }) {
    var steep = false;
    var dx = (toX - fromX).abs();
    var dy = (toY - fromY).abs();

    var fx = fromX;
    var fy = fromY;
    var tx = toX;
    var ty = toY;

    if (dy > dx) {
      steep = true;
      // swap x and y
      var temp = fx;
      fx = fy;
      fy = temp;
      temp = tx;
      tx = ty;
      ty = temp;
      temp = dx;
      dx = dy;
      dy = temp;
    }

    var error = -dx / 2.0;
    final stepX = fx >= tx ? -1 : 1;
    final stepY = fy >= ty ? -1 : 1;
    var runPos = 0;
    final xLimit = tx + stepX;

    for (var x = fx, y = fy; x != xLimit; x += stepX) {
      var rx = x;
      var ry = y;
      if (steep) {
        final temp = rx;
        rx = ry;
        ry = temp;
      }

      final bit = bm.get(x: rx.toInt(), y: ry.toInt());
      if ((runPos == 1) == bit) {
        if (runPos == 2) return _distance(x, y, fx, fy);
        runPos++;
      }
      error += dy;
      if (error <= 0) continue;
      if (y == ty) break;
      y += stepY;
      error -= dx;
    }
    if (runPos == 2) return _distance(tx + stepX, ty, fx, fy);
    return .nan;
  }

  /// Measures the length in pixels of the black-white-black run crossing
  /// the finder edge from ([fromX], [fromY]) towards ([toX], [toY]) and in
  /// the opposite direction; used for module size estimation.
  static double bwbRunLength({
    required Bitmap bm,
    required double fromX,
    required double fromY,
    required double toX,
    required double toY,
  }) {
    var result = _single(bm: bm, fromX: fromX, fromY: fromY, toX: toX, toY: toY);
    var scaleY = 1.0;
    var otherToX = fromX - (toX - fromX);
    if (otherToX < 0) {
      scaleY = fromX / (fromX - otherToX);
      otherToX = 0;
    } else if (otherToX >= bm.width) {
      scaleY = (bm.width - 1 - fromX) / (otherToX - fromX);
      otherToX = (bm.width - 1).toDouble();
    }

    var otherToY = fromY - (toY - fromY) * scaleY;
    var scaleX = 1.0;
    if (otherToY < 0) {
      scaleX = fromY / (fromY - otherToY);
      otherToY = 0;
    } else if (otherToY >= bm.height) {
      scaleX = (bm.height - 1 - fromY) / (otherToY - fromY);
      otherToY = (bm.height - 1).toDouble();
    }
    otherToX = fromX + (otherToX - fromX) * scaleX;

    final res2 = _single(
      bm: bm,
      fromX: fromX,
      fromY: fromY,
      toX: otherToX,
      toY: otherToY,
    );
    result += res2;
    return result - 1.0;
  }

  /// Estimates the module size in pixels from the black-white-black runs
  /// between the finder patterns [p1] and [p2], measured in both
  /// directions (each finder edge crossing spans 7 modules).
  static double moduleSizeAvg({
    required Bitmap bm,
    required Pattern p1,
    required Pattern p2,
  }) {
    final est1 = bwbRunLength(bm: bm, fromX: p1.x, fromY: p1.y, toX: p2.x, toY: p2.y);
    final est2 = bwbRunLength(bm: bm, fromX: p2.x, fromY: p2.y, toX: p1.x, toY: p1.y);
    if (est1.isNaN) return est2 / 7.0;
    if (est2.isNaN) return est1 / 7.0;
    return (est1 + est2) / 14.0;
  }

  /// Returns the 3x3 perspective transform matrix mapping the unit square
  /// onto the quadrilateral (x0, y0)..(x3, y3).
  static List<List<double>> squareToQuadrilateral(
    double x0,
    double y0,
    double x1,
    double y1,
    double x2,
    double y2,
    double x3,
    double y3,
  ) {
    final dx3 = x0 - x1 + x2 - x3;
    final dy3 = y0 - y1 + y2 - y3;

    if (dx3 == 0.0 && dy3 == 0.0) {
      return [
        [x1 - x0, x2 - x1, x0],
        [y1 - y0, y2 - y1, y0],
        [0.0, 0.0, 1.0],
      ];
    }
    final dx1 = x1 - x2;
    final dx2 = x3 - x2;
    final dy1 = y1 - y2;
    final dy2 = y3 - y2;
    final den = dx1 * dy2 - dx2 * dy1;
    final p13 = (dx3 * dy2 - dx2 * dy3) / den;
    final p23 = (dx1 * dy3 - dx3 * dy1) / den;
    return [
      [x1 - x0 + p13 * x1, x3 - x0 + p23 * x3, x0],
      [y1 - y0 + p13 * y1, y3 - y0 + p23 * y3, y0],
      [p13, p23, 1.0],
    ];
  }

  /// Samples a [size] x [size] module grid from [bm] using the perspective
  /// transform mapping the module-space points [to] onto the detected
  /// image-space patterns [from].
  static Bitmap transform({
    required Bitmap bm,
    required int size,
    required List<Pattern> from,
    required List<({double x, double y})> to,
    Bitmap? out,
  }) {
    final p = squareToQuadrilateral(
      to[0].x,
      to[0].y,
      to[1].x,
      to[1].y,
      to[2].x,
      to[2].y,
      to[3].x,
      to[3].y,
    );

    // Inverse (adjugate)
    final qToS = [
      [
        p[1][1] * p[2][2] - p[2][1] * p[1][2],
        p[2][1] * p[0][2] - p[0][1] * p[2][2],
        p[0][1] * p[1][2] - p[1][1] * p[0][2],
      ],
      [
        p[2][0] * p[1][2] - p[1][0] * p[2][2],
        p[0][0] * p[2][2] - p[2][0] * p[0][2],
        p[1][0] * p[0][2] - p[0][0] * p[1][2],
      ],
      [
        p[1][0] * p[2][1] - p[2][0] * p[1][1],
        p[2][0] * p[0][1] - p[0][0] * p[2][1],
        p[0][0] * p[1][1] - p[1][0] * p[0][1],
      ],
    ];

    final sToQ = squareToQuadrilateral(
      from[0].x,
      from[0].y,
      from[1].x,
      from[1].y,
      from[2].x,
      from[2].y,
      from[3].x,
      from[3].y,
    );

    final transform = List.generate(3, (i) {
      return List.generate(3, (qx) {
        var acc = 0.0;
        for (var j = 0; j < 3; j++) {
          acc += sToQ[i][j] * qToS[j][qx];
        }
        return acc;
      });
    });

    final t00 = transform[0][0];
    final t01 = transform[0][1];
    final t02 = transform[0][2];
    final t10 = transform[1][0];
    final t11 = transform[1][1];
    final t12 = transform[1][2];
    final t20 = transform[2][0];
    final t21 = transform[2][1];
    final t22 = transform[2][2];
    final maxSrcX = bm.width - 1;
    final maxSrcY = bm.height - 1;
    final srcWords = bm.wordsPerRow;
    final srcVal = bm.valueWords;

    final resBitmap = out;
    if (resBitmap != null) {
      resBitmap.reset(width: size, height: size);
    }
    final res = resBitmap ?? Bitmap(width: size, height: size);
    for (var y = 0; y < size; y++) {
      final yf = y + 0.5;
      for (var x = 0; x < size; x++) {
        final xf = x + 0.5;
        final den = t20 * xf + t21 * yf + t22;
        final px = (t00 * xf + t01 * yf + t02) / den;
        final py = (t10 * xf + t11 * yf + t12) / den;

        var ix = px.toInt();
        if (ix < 0) ix = 0;
        if (ix > maxSrcX) ix = maxSrcX;
        var iy = py.toInt();
        if (iy < 0) iy = 0;
        if (iy > maxSrcY) iy = maxSrcY;

        final bit = (srcVal[iy * srcWords + (ix >> 5)] >> (ix & 31)) & 1;
        res.set(x: x, y: y, v: bit != 0);
      }
    }
    return res;
  }

  /// Negates a bitmap for reflectance-reversed (light-on-dark) codes.
  static Bitmap _negate(Bitmap bm) => bm.negated();

  /// Applies a 3x3 majority (despeckle) filter to remove isolated noise
  /// pixels while preserving solid black/white runs.
  ///
  /// Implemented with SWAR (SIMD-within-a-register) bit-plane adders: each
  /// 32-bit word processes 32 pixels at once. Horizontal 3-pixel sums are
  /// stored as two bit planes (h0, h1) per word; three row sums are then
  /// combined with carry-save adders and the majority (>= 5 of 9) is derived
  /// from the resulting bit planes. Edge pixels are clamped (replicated),
  /// matching the previous per-pixel implementation.
  static Bitmap despeckle(Bitmap bm, {Bitmap? outBitmap}) {
    const wordMask = 0xFFFFFFFF;
    final width = bm.width;
    final height = bm.height;
    final outRes = outBitmap;
    if (outRes != null) {
      outRes.reset(width: width, height: height);
    }
    final out = outRes ?? Bitmap(width: width, height: height);
    final words = bm.wordsPerRow;
    final src = bm.valueWords;
    final dstV = out.valueWords;
    final dstD = out.definedWords;
    final tailMask = bm.tailMask;
    final lastBit = (width - 1) & 31;
    final lastWord = words - 1;

    // Computes horizontal 3-sum bit planes for the row starting at [base].
    // h0[i] holds the low bits, h1[i] the high bits of (left+center+right).
    void hSum(int base, Uint32List h0, Uint32List h1) {
      for (var i = 0; i < words; i++) {
        final c = src[base + i];
        // Left neighbor (x-1) aligned to x: shift left, carry from prev word.
        var l = (c << 1) & wordMask;
        if (i > 0) {
          l |= src[base + i - 1] >> 31;
        } else {
          l |= c & 1; // clamp: left of x=0 is x=0
        }
        // Right neighbor (x+1) aligned to x: shift right, carry from next word.
        var r = c >> 1;
        if (i < lastWord) {
          r |= (src[base + i + 1] << 31) & wordMask;
        }
        if (i == lastWord) {
          r |= c & (1 << lastBit); // clamp: right of x=width-1 is itself
        }
        // Full adder: l + c + r -> (h0, h1)
        h0[i] = l ^ c ^ r;
        h1[i] = (l & c) | (r & (l ^ c));
      }
    }

    final rows0 = List<Uint32List>.generate(3, (_) => Uint32List(words));
    final rows1 = List<Uint32List>.generate(3, (_) => Uint32List(words));

    // Prime with row 0 (clamped top) and row 0 itself.
    hSum(0, rows0[0], rows1[0]);
    rows0[1].setAll(0, rows0[0]);
    rows1[1].setAll(0, rows1[0]);

    for (var y = 0; y < height; y++) {
      final nextY = y + 1 < height ? y + 1 : height - 1;
      if (nextY == y) {
        // clamp: bottom row replicates itself
        rows0[2].setAll(0, rows0[1]);
        rows1[2].setAll(0, rows1[1]);
      } else {
        hSum(nextY * words, rows0[2], rows1[2]);
      }

      final a0 = rows0[0];
      final b0 = rows0[1];
      final c0 = rows0[2];
      final a1 = rows1[0];
      final b1 = rows1[1];
      final c1 = rows1[2];
      final outBase = y * words;
      for (var i = 0; i < words; i++) {
        final x0 = a0[i];
        final y0 = b0[i];
        final z0 = c0[i];
        final x1 = a1[i];
        final y1 = b1[i];
        final z1 = c1[i];
        // Vertical sums of the three horizontal 3-sums:
        // total = (l0 + 2*l1) + 2*(v0 + 2*v1) = l0 + 2*(l1 + v0) + 4*v1
        final l0 = x0 ^ y0 ^ z0;
        final l1 = (x0 & y0) | (z0 & (x0 ^ y0));
        final v0 = x1 ^ y1 ^ z1;
        final v1 = (x1 & y1) | (z1 & (x1 ^ y1));
        // m = l1 + v0 (2s place), p = m1 + v1 (4s place)
        final m0 = l1 ^ v0;
        final m1 = l1 & v0;
        final p0 = m1 ^ v1;
        final p1 = m1 & v1;
        // total = l0 + 2*m0 + 4*p0 + 8*p1; majority (>= 5 of 9):
        final result = p1 | (p0 & (m0 | l0));
        final mask = i == lastWord ? tailMask : wordMask;
        dstV[outBase + i] = result & mask;
        dstD[outBase + i] = mask;
      }

      // Rotate row buffers: (top, mid, bot) -> (mid, bot, scratch)
      final t0 = rows0[0];
      rows0[0] = rows0[1];
      rows0[1] = rows0[2];
      rows0[2] = t0;
      final t1 = rows1[0];
      rows1[0] = rows1[1];
      rows1[1] = rows1[2];
      rows1[2] = t1;
    }
    return out;
  }

  /// Detects a single QR code in [oBm] and returns its sampled module
  /// bitmap together with the detected pattern points.
  ///
  /// Falls back to an exhaustive scan and then to the negated bitmap
  /// (reflectance reversal) when the initial scan fails. Throws an
  /// [Exception] if no code is found.
  static ({Bitmap bits, List<Pattern> points}) detect(Bitmap oBm, {bool strict = true, QrDecoderState? state}) {
    FinderPoints? trio;
    var bm = oBm;
    try {
      trio = findFinder(bm, strict: strict, state: state);
    } on Exception catch (_) {
      // Retrying with an exhaustive scan for small codes in large/noisy images
      try {
        trio = findFinder(bm, exhaustive: true, strict: strict, state: state);
      } on Exception catch (_) {
        // Retrying with negated bitmap for reflectance reversal
        final neg = _negate(bm);
        try {
          trio = findFinder(neg, strict: strict, state: state);
        } on Exception catch (_) {
          trio = findFinder(neg, exhaustive: true, strict: strict, state: state);
        }
        bm = neg; // Use negated bitmap from here on
      }
    }
    return detectTrio(bm: bm, trio: trio, state: state);
  }

  /// Detects all QR codes in the bitmap, one result per valid finder trio.
  ///
  /// Falls back to the negated bitmap (reflectance reversal) when nothing
  /// is found. Trios that fail validation or extraction are skipped instead
  /// of aborting the whole detection.
  static List<({Bitmap bits, List<Pattern> points})> detectMulti(Bitmap oBm, {QrDecoderState? state}) {
    List<({Bitmap bits, List<Pattern> points})> detectAll(Bitmap bm) {
      final results = <({Bitmap bits, List<Pattern> points})>[];
      findFinderMulti(
        bm,
        validate: (trio) {
          try {
            results.add(detectTrio(bm: bm, trio: trio, state: state));
            return true;
          } on Exception catch (e) {
            qrLog(() => 'Detector.detectMulti: skipping trio ($e)');
            return false;
          }
        },
      );
      return results;
    }

    var results = detectAll(oBm);
    if (results.isNotEmpty) return results;
    // Retrying with negated bitmap for reflectance reversal
    results = detectAll(_negate(oBm));
    if (results.isNotEmpty) return results;
    // Retrying with a despeckled bitmap for noisy inputs
    final smooth = despeckle(oBm, outBitmap: state?._sampled);
    results = detectAll(smooth);
    if (results.isNotEmpty) return results;
    return detectAll(_negate(smooth));
  }

  /// Extracts and samples the QR code described by a single finder [trio].
  static ({Bitmap bits, List<Pattern> points}) detectTrio({
    required Bitmap bm,
    required FinderPoints trio,
    QrDecoderState? state,
  }) {
    final tl = trio.$1;
    final tr = trio.$2;
    final bl = trio.$3;

    final moduleSize = (moduleSizeAvg(bm: bm, p1: tl, p2: tr) + moduleSizeAvg(bm: bm, p1: tl, p2: bl)) / 2.0;
    qrLog(
      () => 'Detector.detect: tl=(${tl.x},${tl.y}) tr=(${tr.x},${tr.y}) bl=(${bl.x},${bl.y}) moduleSize=$moduleSize',
    );
    if (moduleSize < 1.0) throw Exception('invalid moduleSize = $moduleSize');

    final tltr = (_distance(tl.x, tl.y, tr.x, tr.y) / moduleSize + 0.5).toInt();
    final tlbl = (_distance(tl.x, tl.y, bl.x, bl.y) / moduleSize + 0.5).toInt();
    var size = ((tltr + tlbl) ~/ 2) + 7;

    final rem = size % 4;
    if (rem == 0) {
      size++;
    } else if (rem == 2) {
      size--;
    } else if (rem == 3) {
      size -= 2;
    }

    final version = (size - 17) ~/ 4;
    qrLog(() => 'Detector.detect: estimated size=$size, version=$version');
    QrInfo.validateVersion(version);

    Pattern? alignmentPattern;
    if (QrInfo.alignmentPatterns(version: version).isNotEmpty) {
      final brEstX = tr.x - tl.x + bl.x;
      final brEstY = tr.y - tl.y + bl.y;
      final c = 1.0 - 3.0 / (QrInfo.size(version: version) - 7);

      final est = Pattern(
        x: tl.x + c * (brEstX - tl.x),
        y: tl.y + c * (brEstY - tl.y),
        moduleSize: moduleSize,
      );

      for (final i in [4, 8, 16]) {
        try {
          alignmentPattern = findAlignment(bm: bm, est: est, allowanceFactor: i.toDouble());
          qrLog(() => 'Detector.detect: found alignment pattern at (${alignmentPattern!.x},${alignmentPattern.y})');
          break;
        } on Exception catch (_) {}
      }
      if (alignmentPattern == null) {
        qrLog(() => 'Detector.detect: alignment pattern not found, using estimated bottom-right');
      }
    }

    const toTL = (x: 3.5, y: 3.5);
    final toTR = (x: size - 3.5, y: 3.5);
    final toBL = (x: 3.5, y: size - 3.5);

    Pattern br;
    ({double x, double y}) toBR;
    if (alignmentPattern != null) {
      br = alignmentPattern;
      toBR = (x: size - 6.5, y: size - 6.5);
    } else {
      br = Pattern(
        x: tr.x - tl.x + bl.x,
        y: tr.y - tl.y + bl.y,
        moduleSize: moduleSize,
      );
      toBR = (x: size - 3.5, y: size - 3.5);
    }

    final from = [tl, tr, br, bl];
    final to = [toTL, toTR, toBR, toBL];
    final bits = transform(bm: bm, size: size, from: from, to: to, out: state?._sampled);

    return (bits: bits, points: from);
  }

  /// Parses the format and version information of the sampled code [bm],
  /// returning its version, mask index, and error correction level.
  ///
  /// Both format/version copies are read, and up to 3 bit errors are
  /// tolerated per field. Throws an [Exception] on unrecoverable format or
  /// version patterns.
  static ({int version, int mask, ErrorCorrection ecc}) parseInfo(Bitmap bm) {
    final size = bm.height;
    final infoBits = _readInfoBits(bm);

    ErrorCorrection? ecc;
    int? mask;
    var bestFormatScore = 256;
    ErrorCorrection? bestEcc;
    int? bestMask;

    for (final e in ErrorCorrection.values) {
      for (var m = 0; m < 8; m++) {
        final bits = QrInfo.formatBits(ecc: e, maskIdx: m);
        if (bits == infoBits.format1 || bits == infoBits.format2) {
          ecc = e;
          mask = m;
          break;
        }
        final score1 = QrInfo.popcnt(infoBits.format1 ^ bits);
        if (score1 < bestFormatScore) {
          bestFormatScore = score1;
          bestEcc = e;
          bestMask = m;
        }
        if (infoBits.format1 != infoBits.format2) {
          final score2 = QrInfo.popcnt(infoBits.format2 ^ bits);
          if (score2 < bestFormatScore) {
            bestFormatScore = score2;
            bestEcc = e;
            bestMask = m;
          }
        }
      }
      if (ecc != null) break;
    }

    if (ecc == null && bestFormatScore <= 3) {
      ecc = bestEcc;
      mask = bestMask;
    }
    if (ecc == null || mask == null) throw Exception('invalid format pattern');

    int? version = (size - 17) ~/ 4;
    if (version < 7) {
      QrInfo.validateVersion(version);
    } else {
      version = null;
      var bestVerScore = 256;
      int? bestVer;

      for (var v = 7; v <= 40; v++) {
        final bits = QrInfo.versionBits(version: v);
        if (bits == infoBits.version1 || bits == infoBits.version2) {
          version = v;
          break;
        }
        final score1 = QrInfo.popcnt(infoBits.version1 ^ bits);
        if (score1 < bestVerScore) {
          bestVerScore = score1;
          bestVer = v;
        }
        if (infoBits.version1 != infoBits.version2) {
          final score2 = QrInfo.popcnt(infoBits.version2 ^ bits);
          if (score2 < bestVerScore) {
            bestVerScore = score2;
            bestVer = v;
          }
        }
      }

      if (version == null && bestVerScore <= 3) {
        version = bestVer;
      }
      if (version == null) throw Exception('invalid version pattern');
      if (QrInfo.size(version: version) != size) throw Exception('invalid version size');
    }

    return (version: version, mask: mask, ecc: ecc);
  }

  static ({int version1, int version2, int format1, int format2}) _readInfoBits(Bitmap bm) {
    final size = bm.height;
    int readBit(int x, int y, int out) {
      return (out << 1) | (bm.get(x: x, y: y) ? 1 : 0);
    }

    var version1 = 0;
    for (var y = 5; y >= 0; y--) {
      for (var x = size - 9; x >= size - 11; x--) {
        version1 = readBit(x, y, version1);
      }
    }

    var version2 = 0;
    for (var x = 5; x >= 0; x--) {
      for (var y = size - 9; y >= size - 11; y--) {
        version2 = readBit(x, y, version2);
      }
    }

    var format1 = 0;
    for (var x = 0; x < 6; x++) {
      format1 = readBit(x, 8, format1);
    }
    format1 = readBit(7, 8, format1);
    format1 = readBit(8, 8, format1);
    format1 = readBit(8, 7, format1);
    for (var y = 5; y >= 0; y--) {
      format1 = readBit(8, y, format1);
    }

    var format2 = 0;
    for (var y = size - 1; y >= size - 7; y--) {
      format2 = readBit(8, y, format2);
    }
    for (var x = size - 8; x < size; x++) {
      format2 = readBit(x, 8, format2);
    }

    return (version1: version1, version2: version2, format1: format1, format2: format2);
  }
}

/// Decodes QR code from an image.
class QrDecoder {
  /// Decodes the single most prominent QR code in [image].
  ///
  /// Throws an [Exception] if no QR code can be detected or decoded; see
  /// [decodeMulti] for a non-throwing, multi-code variant.
  ///
  /// Use [state] to reuse buffers across multiple calls and reduce GC pressure.
  /// Extraction of result image data can be configured via [options].
  static QrDecodeResult decode(
    QrImage image, {
    QrDecoderState? state,
    QrDecodeOptions options = const QrDecodeOptions(),
  }) {
    options.resultImage.validate();
    qrLog(() => 'QrDecoder.decode(size: ${image.width}x${image.height})');
    final bmp = Binarizer.toBitmap(image, state: state);
    try {
      final detected = Detector.detect(bmp, state: state);
      return _toResult(
        bits: detected.bits,
        points: detected.points,
        image: image,
        options: options,
      );
    } on Exception catch (_) {
      // The strict trio validation can reject heavily distorted codes
      // (perspective, rotation); retry without it.
      final detected = Detector.detect(bmp, strict: false, state: state);
      return _toResult(
        bits: detected.bits,
        points: detected.points,
        image: image,
        options: options,
      );
    }
  }

  /// Builds a [QrDecodeResult] from a sampled code and its detected points.
  static QrDecodeResult _toResult({
    required Bitmap bits,
    required List<Pattern> points,
    required QrImage image,
    required QrDecodeOptions options,
  }) {
    final detailed = decodeBitmapDetailed(bits);
    final size = bits.height;
    final tl = points[0];
    final tr = points[1];
    final bl = points[3];
    // Module axes in image space; finder centers are (size - 7) modules apart.
    final d = (size - 7).toDouble();
    final ax = (tr.x - tl.x) / d;
    final ay = (tr.y - tl.y) / d;
    final bx = (bl.x - tl.x) / d;
    final by = (bl.y - tl.y) / d;
    // The top-left finder center sits at module (3.5, 3.5).
    ({double x, double y}) corner(double u, double v) => (
      x: tl.x + (u - 3.5) * ax + (v - 3.5) * bx,
      y: tl.y + (u - 3.5) * ay + (v - 3.5) * by,
    );
    final s = size.toDouble();
    final corners = [corner(0, 0), corner(s, 0), corner(0, s), corner(s, s)];
    var minX = corners.first.x;
    var minY = corners.first.y;
    var maxX = corners.first.x;
    var maxY = corners.first.y;
    for (final c in corners) {
      minX = math.min(minX, c.x);
      minY = math.min(minY, c.y);
      maxX = math.max(maxX, c.x);
      maxY = math.max(maxY, c.y);
    }
    final moduleSize = (math.sqrt(ax * ax + ay * ay) + math.sqrt(bx * bx + by * by)) / 2.0;

    final resultImage = _extractResultImage(
      image: image,
      options: options.resultImage,
      bits: bits,
      points: points,
      bounds: (minX: minX, minY: minY, maxX: maxX, maxY: maxY),
    );

    return QrDecodeResult(
      text: detailed.text,
      bounds: QrBounds(minX: minX, minY: minY, maxX: maxX, maxY: maxY),
      points: points,
      version: detailed.version,
      size: size,
      ecc: detailed.ecc,
      mask: detailed.mask,
      moduleSize: moduleSize,
      resultImage: resultImage,
    );
  }

  /// Decodes every QR code found in the image.
  ///
  /// Returns the decoded results in detection order, deduplicated by
  /// payload. Unlike [decode], this never throws when nothing is found —
  /// it returns an empty list instead. Codes that are detected but fail to
  /// decode are skipped.
  ///
  /// Use [state] to reuse buffers across multiple calls and reduce GC pressure.
  /// Extraction of result image data can be configured via [options].
  static List<QrDecodeResult> decodeMulti(
    QrImage image, {
    QrDecoderState? state,
    QrDecodeOptions options = const QrDecodeOptions(),
  }) {
    options.resultImage.validate();
    qrLog(() => 'QrDecoder.decodeMulti(size: ${image.width}x${image.height})');
    final bmp = Binarizer.toBitmap(image, state: state);
    var results = _decodeAllInBitmap(bmp, image: image, options: options, state: state);
    if (results.isNotEmpty) return results;
    // Retrying with negated bitmap for reflectance reversal
    results = _decodeAllInBitmap(Detector._negate(bmp), image: image, options: options, state: state);
    if (results.isNotEmpty) return results;
    // Retrying with a despeckled bitmap for noisy inputs
    final smooth = Detector.despeckle(bmp, outBitmap: state?._sampled);
    results = _decodeAllInBitmap(smooth, image: image, options: options, state: state);
    if (results.isNotEmpty) return results;
    return _decodeAllInBitmap(
      Detector._negate(smooth),
      image: image,
      options: options,
      state: state,
    );
  }

  /// Decodes every trio in [bm], accepting a trio only when it decodes.
  static List<QrDecodeResult> _decodeAllInBitmap(
    Bitmap bm, {
    required QrImage image,
    required QrDecodeOptions options,
    QrDecoderState? state,
  }) {
    final results = <QrDecodeResult>[];
    Detector.findFinderMulti(
      bm,
      validate: (trio) {
        try {
          final detected = Detector.detectTrio(bm: bm, trio: trio, state: state);
          final result = _toResult(
            bits: detected.bits,
            points: detected.points,
            image: image,
            options: options,
          );
          if (!results.any((r) => r.text == result.text)) results.add(result);
          return true;
        } on Exception catch (e) {
          qrLog(() => 'QrDecoder.decodeMulti: skipping undecodable trio ($e)');
          return false;
        }
      },
    );
    return results;
  }

  /// Decodes a sampled QR bitmap and returns its text payload; shorthand
  /// for [decodeBitmapDetailed].
  static String decodeBitmap(Bitmap bm) => decodeBitmapDetailed(bm).text;

  static QrResultImage? _extractResultImage({
    required QrImage image,
    required QrResultImageOptions options,
    required Bitmap bits,
    required List<Pattern> points,
    required ({double minX, double minY, double maxX, double maxY}) bounds,
  }) {
    if (options.mode == QrResultImageMode.none) return null;

    final QrRect sourceRect;
    final int outWidth;
    final int outHeight;
    final QrResultImageFormat outFormat;
    final Uint8List outData;
    final int pixelStride;

    switch (options.mode) {
      case QrResultImageMode.full:
        sourceRect = QrRect(left: 0, top: 0, width: image.width, height: image.height);
        outWidth = image.width;
        outHeight = image.height;
        break;
      case QrResultImageMode.crop:
        final left = math.max(0, (bounds.minX - options.padding).floor());
        final top = math.max(0, (bounds.minY - options.padding).floor());
        final right = math.min(image.width, (bounds.maxX + options.padding).ceil());
        final bottom = math.min(image.height, (bounds.maxY + options.padding).ceil());
        sourceRect = QrRect(left: left, top: top, width: right - left, height: bottom - top);
        outWidth = sourceRect.width;
        outHeight = sourceRect.height;
        break;
      case QrResultImageMode.normalized:
      case QrResultImageMode.modules:
        // sourceRect for these is the bounding box clipped to image
        final left = math.max(0, bounds.minX.floor());
        final top = math.max(0, bounds.minY.floor());
        final right = math.min(image.width, bounds.maxX.ceil());
        final bottom = math.min(image.height, bounds.maxY.ceil());
        sourceRect = QrRect(left: left, top: top, width: right - left, height: bottom - top);
        outWidth = bits.width;
        outHeight = bits.height;
        break;
      default:
        return null;
    }

    // Handle maxDimension
    var targetWidth = outWidth;
    var targetHeight = outHeight;
    if (options.maxDimension != null) {
      final maxDim = options.maxDimension!;
      if (targetWidth > maxDim || targetHeight > maxDim) {
        if (targetWidth > targetHeight) {
          targetHeight = (targetHeight * maxDim / targetWidth).round();
          targetWidth = maxDim;
        } else {
          targetWidth = (targetWidth * maxDim / targetHeight).round();
          targetHeight = maxDim;
        }
      }
    }

    outFormat = options.format == QrResultImageFormat.source ? _toQrFormat(image.format) : options.format;
    pixelStride = _getPixelStride(outFormat);
    final bytesPerRow = targetWidth * pixelStride;
    outData = Uint8List(targetHeight * bytesPerRow);

    if (options.mode == QrResultImageMode.modules) {
      for (var y = 0; y < targetHeight; y++) {
        for (var x = 0; x < targetWidth; x++) {
          final srcX = (x * bits.width / targetWidth).floor();
          final srcY = (y * bits.height / targetHeight).floor();
          final val = bits.get(x: srcX, y: srcY) ? 0 : 255;
          _writePixel(outData, y * bytesPerRow + x * pixelStride, val, outFormat);
        }
      }
    } else if (options.mode == QrResultImageMode.normalized) {
      // Perspective transform back to source image
      final size = bits.width;
      final tl = points[0];
      final tr = points[1];
      final bl = points[3];
      // We need the 4th point (bottom-right). Detector.detect returns 4 points.
      // finder centers are (size - 7) modules apart.
      final d = (size - 7).toDouble();
      final ax = (tr.x - tl.x) / d;
      final ay = (tr.y - tl.y) / d;
      final bx = (bl.x - tl.x) / d;
      final by = (bl.y - tl.y) / d;

      for (var y = 0; y < targetHeight; y++) {
        for (var x = 0; x < targetWidth; x++) {
          final u = (x * size / targetWidth).toDouble();
          final v = (y * size / targetHeight).toDouble();
          final srcX = (tl.x + (u - 3.5) * ax + (v - 3.5) * bx).round();
          final srcY = (tl.y + (u - 3.5) * ay + (v - 3.5) * by).round();
          final val = _readGrayscale(image, srcX, srcY);
          _writePixel(outData, y * bytesPerRow + x * pixelStride, val, outFormat);
        }
      }
    } else {
      // Full or Crop
      for (var y = 0; y < targetHeight; y++) {
        for (var x = 0; x < targetWidth; x++) {
          final srcX = sourceRect.left + (x * sourceRect.width / targetWidth).floor();
          final srcY = sourceRect.top + (y * sourceRect.height / targetHeight).floor();
          final val = _readGrayscale(image, srcX, srcY);
          _writePixel(outData, y * bytesPerRow + x * pixelStride, val, outFormat);
        }
      }
    }

    return QrResultImage(
      width: targetWidth,
      height: targetHeight,
      data: outData,
      format: outFormat,
      mode: options.mode,
      sourceRect: sourceRect,
      bytesPerRow: bytesPerRow,
      pixelStride: pixelStride,
    );
  }

  static int _readGrayscale(QrImage image, int x, int y) {
    if (x < 0 || x >= image.width || y < 0 || y >= image.height) return 255;
    final offset = y * image.bytesPerRow + x * image.pixelStride;
    switch (image.format) {
      case ImageFormat.grayscale:
        return image.data[offset];
      case ImageFormat.rgb:
        return (image.data[offset] * 299 + image.data[offset + 1] * 587 + image.data[offset + 2] * 114) ~/ 1000;
      case ImageFormat.rgba:
        return (image.data[offset] * 299 + image.data[offset + 1] * 587 + image.data[offset + 2] * 114) ~/ 1000;
    }
  }

  static void _writePixel(Uint8List data, int offset, int gray, QrResultImageFormat format) {
    switch (format) {
      case QrResultImageFormat.grayscale:
      case QrResultImageFormat.source: // source in QrResultImage is never passed here, it's resolved to actual format
        data[offset] = gray;
        break;
      case QrResultImageFormat.rgba:
        data[offset] = gray;
        data[offset + 1] = gray;
        data[offset + 2] = gray;
        data[offset + 3] = 255;
        break;
      case QrResultImageFormat.binary:
        data[offset] = gray < 128 ? 1 : 0;
        break;
    }
  }

  static QrResultImageFormat _toQrFormat(ImageFormat format) {
    switch (format) {
      case ImageFormat.grayscale:
        return QrResultImageFormat.grayscale;
      case ImageFormat.rgb:
      case ImageFormat.rgba:
        return QrResultImageFormat.rgba;
    }
  }

  static int _getPixelStride(QrResultImageFormat format) {
    switch (format) {
      case QrResultImageFormat.grayscale:
      case QrResultImageFormat.binary:
        return 1;
      case QrResultImageFormat.rgba:
        return 4;
      case QrResultImageFormat.source:
        return 1; // Should be resolved
    }
  }

  /// Decodes a sampled QR bitmap, returning the payload together with the
  /// parsed code parameters (version, error correction level, mask).
  static ({String text, int version, ErrorCorrection ecc, int mask}) decodeBitmapDetailed(Bitmap bm) {
    qrLog(() => 'QrDecoder.decodeBitmap(size: ${bm.width}x${bm.height})');
    final size = bm.height;
    if (size < 21 || (size & 0x03) != 1 || size != bm.width) {
      throw Exception('decode: invalid size=$size');
    }

    final info = Detector.parseInfo(bm);
    final version = info.version;
    final ecc = info.ecc;
    final mask = info.mask;
    qrLog(() => 'QrDecoder.decodeBitmap: version=$version, ecc=$ecc, mask=$mask');
    // Use a clean template for bit extraction
    final tpl = drawTemplate(version: version, ecc: ecc, maskIdx: mask, test: true);
    final cap = QrInfo.capacity(version: version, ecc: ecc);
    final bytes = Uint8List(cap.total);

    var pos = 0;
    var buf = 0;
    var bitPos = 0;

    final pattern = patterns[mask];

    zigzag(
      tpl: tpl,
      maskIdx: mask,
      fn: (x, y, m) {
        final val = bm.get(x: x, y: y) ^ pattern(x, y);
        buf = (buf << 1) | (val ? 1 : 0);
        bitPos++;
        if (bitPos == 8) {
          if (pos < bytes.length) {
            bytes[pos++] = buf;
          }
          bitPos = 0;
          buf = 0;
        }
      },
    );

    if (pos != cap.total) throw Exception('decode: pos=$pos, total=${cap.total}');

    final rs = Rs(eccWords: cap.words);
    final correctedData = Uint8List(cap.capacity ~/ 8);
    var cPos = 0;

    // Blocks info
    final numBlocks = cap.numBlocks;
    final shortBlocks = cap.shortBlocks;
    final blockLen = cap.blockLen;
    final eccWords = cap.words;
    qrLog(
      () =>
          'QrDecoder.decodeBitmap: deinterleaving $numBlocks blocks (short: $shortBlocks, len: $blockLen, ecc: $eccWords)',
    );
    final dataBlocks = List.generate(
      numBlocks,
      (j) => Uint8List(j < shortBlocks ? blockLen + eccWords : blockLen + 1 + eccWords),
    );

    // Deinterleave full blocks
    var readPos = 0;
    // 1. Data bytes
    for (var i = 0; i < blockLen; i++) {
      for (var j = 0; j < numBlocks; j++) {
        dataBlocks[j][i] = bytes[readPos++];
      }
    }
    // 2. Extra data byte for long blocks
    for (var j = shortBlocks; j < numBlocks; j++) {
      dataBlocks[j][blockLen] = bytes[readPos++];
    }
    // 3. ECC bytes
    for (var i = 0; i < eccWords; i++) {
      for (var j = 0; j < numBlocks; j++) {
        final bLen = j < shortBlocks ? blockLen : blockLen + 1;
        dataBlocks[j][bLen + i] = bytes[readPos++];
      }
    }

    // RS Decode each block
    for (var j = 0; j < numBlocks; j++) {
      final bLen = j < shortBlocks ? blockLen : blockLen + 1;

      // The Rs.decode implementation in gf.dart expects the block to be in the order:
      // data bytes, then ecc bytes.
      // But it looks like my dataBlocks[j] already has [data, ecc] because:
      // 1. Data bytes are filled into dataBlocks[j][0...bLen-1]
      // 2. ECC bytes are filled into dataBlocks[j][bLen...bLen+eccWords-1]

      final corrected = rs.decode(dataBlocks[j]);
      for (var i = 0; i < bLen; i++) {
        correctedData[cPos++] = corrected[i];
      }
    }

    final text = _decodePayload(version: version, data: correctedData);
    return (text: text, version: version, ecc: ecc, mask: mask);
  }

  static int _getTSBlockOffset(int version, ErrorCorrection ecc, int blockIdx) {
    final cap = QrInfo.capacity(version: version, ecc: ecc);
    final shortBlocks = cap.shortBlocks;
    final blockLen = cap.blockLen;
    final eccWords = cap.words;

    var offset = 0;
    for (var i = 0; i < blockIdx; i++) {
      final len = (i < shortBlocks ? blockLen : blockLen + 1);
      offset += len + eccWords;
    }
    return offset;
  }

  static String _decodePayload({required int version, required Uint8List data}) {
    qrLog(() => 'QrDecoder._decodePayload: version=$version, dataLen=${data.length}');
    var bits = data.map((b) => QrInfo.bin(b, 8)).join();
    String readBits(int n) {
      if (n > bits.length) throw Exception('Not enough bits');
      final val = bits.substring(0, n);
      bits = bits.substring(n);
      return val;
    }

    int toNum(String b) => int.parse(b, radix: 2);

    final resBuffer = StringBuffer();
    // ignore: unused_local_variable
    var eci = 26; // Default to UTF-8

    while (bits.length >= 4) {
      final modeBits = readBits(4);
      final mode = QrInfo.modeFromBits(modeBits);
      qrLogVerbose('QrDecoder._decodePayload: mode=$mode at bitOffset=${data.length * 8 - bits.length - 4}');
      if (mode == null) break; // Terminator or unknown

      if (mode == .eci) {
        final first = toNum(readBits(8));
        if ((first & 0x80) == 0) {
          eci = first;
        } else if ((first & 0xC0) == 0x80) {
          eci = ((first & 0x3F) << 8) | toNum(readBits(8));
        } else {
          eci = ((first & 0x1F) << 16) | toNum(readBits(16));
        }
        continue;
      }

      final countBits = QrInfo.lengthBits(version: version, type: mode);
      if (bits.length < countBits) break;
      var count = toNum(readBits(countBits));

      if (mode == .numeric) {
        while (count >= 3) {
          final v = toNum(readBits(10));
          resBuffer.write(v.toString().padLeft(3, '0'));
          count -= 3;
        }
        if (count == 2) {
          final v = toNum(readBits(7));
          resBuffer.write(v.toString().padLeft(2, '0'));
        } else if (count == 1) {
          final v = toNum(readBits(4));
          resBuffer.write(v.toString());
        }
      } else if (mode == .alphanumeric) {
        while (count >= 2) {
          final v = toNum(readBits(11));
          final c1 = v ~/ 45;
          final c2 = v % 45;
          resBuffer
            ..write(QrInfo.alphanumericAlphabet[c1])
            ..write(QrInfo.alphanumericAlphabet[c2]);
          count -= 2;
        }
        if (count == 1) {
          final v = toNum(readBits(6));
          resBuffer.write(QrInfo.alphanumericAlphabet[v]);
        }
      } else if (mode == .byte) {
        final byteList = <int>[];
        for (var i = 0; i < count; i++) {
          byteList.add(toNum(readBits(8)));
        }
        final bytesFromBits = Uint8List.fromList(byteList);
        // Use utf8 decoder for byte mode if possible
        try {
          resBuffer.write(utf8.decode(bytesFromBits));
        } on Exception catch (_) {
          resBuffer.write(String.fromCharCodes(bytesFromBits));
        }
      } else if (mode == .kanji) {
        throw Exception('Kanji mode not supported');
      }
    }
    return resBuffer.toString();
  }
}

/// Convenience alias matching the reference implementation's `Uint32Array`.
typedef Uint32Array = Uint32List;
