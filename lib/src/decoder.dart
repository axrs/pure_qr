import 'dart:math' as math;
import 'dart:typed_data';
import 'bitmap.dart';

/// Supported image formats for decoding.
enum ImageFormat {
  rgb,
  rgba,
}

/// A simple image structure matching the input requirements.
class QrImage {
  final int width;
  final int height;
  final Uint8List data;
  final ImageFormat format;

  QrImage({
    required this.width,
    required this.height,
    required this.data,
    required this.format,
  });

  int get bytesPerPixel => format == ImageFormat.rgb ? 3 : 4;
}

/// Core binarization and grayscale logic.
class Binarizer {
  static const int grayscaleBlockSize = 8;
  static const int grayscaleRange = 24;

  static final Uint16List sum16 = Uint16List(1 << 16);
  static final Uint8List min16 = Uint8List(1 << 16);
  static final Uint8List max16 = Uint8List(1 << 16);

  static bool _lutsInitialized = false;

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

  /// Converts an image to a monochrome Bitmap.
  static Bitmap toBitmap(QrImage image) {
    initLuts();
    final width = image.width;
    final height = image.height;
    final data = image.data;
    final bytesPerPixel = image.bytesPerPixel;
    final pixLen = height * width;
    final brightness = Uint8List(pixLen);

    if (image.format == ImageFormat.rgba) {
      final data = image.data;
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
    } else {
      for (var i = 0, j = 0; i < data.length; i += bytesPerPixel) {
        final r = data[i];
        final g = data[i + 1];
        final b = data[i + 2];
        brightness[j++] = ((r + 2 * g + b) >> 2) & 0xff;
      }
    }

    var spreadSum = 0;
    var spreadCnt = 0;
    final spreadStep = bytesPerPixel * 16;
    for (var i = 0; i < data.length; i += spreadStep) {
      final r = data[i];
      final g = data[i + 1];
      final b = data[i + 2];
      final hi = math.max(r, math.max(g, b));
      final lo = math.min(r, math.min(g, b));
      spreadSum += hi - lo;
      spreadCnt++;
    }
    final spreadMean = spreadSum / spreadCnt;

    const block = grayscaleBlockSize;
    if (width < block * 5 || height < block * 5) throw Exception('image too small');
    final bWidth = (width + block - 1) ~/ block;
    final bHeight = (height + block - 1) ~/ block;
    final maxY = height - block;
    final maxX = width - block;
    final blockLen = bWidth * bHeight;
    final blockState = Uint32Array(blockLen);

    var hiRangeCnt = 0;
    var veryLowCnt = 0;
    final padW = (width + 3) & ~3;
    var statStride = width;
    Uint32List stat32;

    if ((width & 3) != 0) {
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
        veryLowFrac > 0.55 && veryLowFrac < 0.66 && hiRangeFrac < 0.02 && spreadMean > 10 && spreadMean < 20
            ? -1
            : 0;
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

    final matrix = Bitmap(width: width, height: height);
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
            for (var xx = 0; xx < block; xx++) {
              matrix.set(x: xPos + xx, y: yPos + yy, v: true);
            }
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
          for (var xx = 0; xx < block; xx++) {
            if (brightness[pos + xx] <= cut) {
              matrix.set(x: xPos + xx, y: yPos + yy, v: true);
            }
          }
        }
      }
    }
    return matrix;
  }
}

/// Compatibility typedefs for TypedData in porting
typedef Uint32Array = Uint32List;
