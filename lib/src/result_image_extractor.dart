import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/bounds.dart';
import 'package:pure_qr/src/code_frame.dart';
import 'package:pure_qr/src/decode_options.dart';
import 'package:pure_qr/src/image.dart';
import 'package:pure_qr/src/result_image.dart';

typedef _ImageSize = ({int width, int height});

/// Returns the brightness for a pixel of the result.
typedef _ReadPixel = int Function(int x, int y);

/// Returns the image that [options] asks for, or `null` if they ask for no image.
///
/// The code with the modules [bits] is at the position [frame] of [image].
QrResultImage? extractResultImage(
  QrImage image,
  QrResultImageOptions options, {
  required Bitmap bits,
  required CodeFrame frame,
}) {
  final mode = options.mode;
  if (mode == .none) return null;
  final source = _sourceRect(image, frame.bounds, options);
  final isCode = mode == .normalized || mode == .modules;
  final full = isCode ? (width: frame.size, height: frame.size) : (width: source.width, height: source.height);
  final size = _limitSize(full, max: options.maxDimension);
  final format = options.format == .source ? _formatOf(image) : options.format;
  final read = switch (mode) {
    .modules => _moduleReader(bits, size),
    .normalized => _normalizedReader(image, frame, size),
    .none || .crop || .full => _sourceReader(image, source, size),
  };
  return _writeImage(size, format, read, mode: mode, source: source);
}

/// Returns the part of [image] that the result shows.
QrRect _sourceRect(QrImage image, QrBounds bounds, QrResultImageOptions options) {
  if (options.mode == .full) return QrRect(left: 0, top: 0, width: image.width, height: image.height);
  final padding = options.mode == .crop ? options.padding : 0;
  final left = math.max(0, (bounds.minX - padding).floor());
  final top = math.max(0, (bounds.minY - padding).floor());
  final right = math.min(image.width, (bounds.maxX + padding).ceil());
  final bottom = math.min(image.height, (bounds.maxY + padding).ceil());
  return QrRect(left: left, top: top, width: right - left, height: bottom - top);
}

/// Returns [size], or a smaller size with the same proportions if a side is longer than [max].
_ImageSize _limitSize(_ImageSize size, {required int? max}) {
  final (:width, :height) = size;
  if (max == null || (width <= max && height <= max)) return size;
  return width > height
      ? (width: max, height: (height * max / width).round())
      : (width: (width * max / height).round(), height: max);
}

QrResultImageFormat _formatOf(QrImage image) => switch (image.format) {
  .grayscale => .grayscale,
  .rgb || .rgba => .rgba,
};

_ReadPixel _moduleReader(Bitmap bits, _ImageSize size) =>
    (x, y) => bits.get(x: x * bits.width ~/ size.width, y: y * bits.height ~/ size.height) ? 0 : 0xFF;

_ReadPixel _normalizedReader(QrImage image, CodeFrame frame, _ImageSize size) => (x, y) {
  final position = frame.locate(x * frame.size / size.width, y * frame.size / size.height);
  return _readGray(image, x: position.x.round(), y: position.y.round());
};

_ReadPixel _sourceReader(QrImage image, QrRect source, _ImageSize size) =>
    (x, y) => _readGray(
      image,
      x: source.left + x * source.width ~/ size.width,
      y: source.top + y * source.height ~/ size.height,
    );

/// Returns the brightness of a pixel (ITU-R BT.601), or white outside the image.
int _readGray(QrImage image, {required int x, required int y}) {
  if (x < 0 || x >= image.width || y < 0 || y >= image.height) return 0xFF;
  final data = image.data;
  final offset = y * image.bytesPerRow + x * image.pixelStride;
  return switch (image.format) {
    .grayscale => data[offset],
    .rgb || .rgba => (data[offset] * 299 + data[offset + 1] * 587 + data[offset + 2] * 114) ~/ 1000,
  };
}

QrResultImage _writeImage(
  _ImageSize size,
  QrResultImageFormat format,
  _ReadPixel read, {
  required QrResultImageMode mode,
  required QrRect source,
}) {
  final (:width, :height) = size;
  final stride = format == .rgba ? 4 : 1;
  final data = Uint8List(width * height * stride);
  for (var y = 0, offset = 0; y < height; y++) {
    for (var x = 0; x < width; x++, offset += stride) {
      _writeGray(data, offset, read(x, y), format: format);
    }
  }
  return QrResultImage(
    width: width,
    height: height,
    data: data,
    format: format,
    mode: mode,
    sourceRect: source,
    bytesPerRow: width * stride,
    pixelStride: stride,
  );
}

void _writeGray(Uint8List data, int offset, int gray, {required QrResultImageFormat format}) {
  switch (format) {
    case .grayscale || .source:
      data[offset] = gray;
    case .rgba:
      data
        ..fillRange(offset, offset + 3, gray)
        ..[offset + 3] = 0xFF;
    case .binary:
      data[offset] = gray < 128 ? 1 : 0;
  }
}
