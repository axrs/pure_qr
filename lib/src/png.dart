import 'dart:typed_data';

import 'package:pure_qr/src/image.dart';
import 'package:pure_qr/src/raster.dart';
import 'package:pure_qr/src/result.dart';
import 'package:pure_qr/src/style.dart';
import 'package:pure_qr/src/symbol.dart';

/// Writes an image as a PNG file.
abstract final class QrPng {
  /// Returns the PNG file of [symbol] in [style], with [size] x [size] pixels.
  ///
  /// The result is a [QrFailure] with [QrFailureReason.invalidOptions] if a value of the style is not permitted, or if
  /// [size] is not 1 to [kMaxRasterSize].
  static QrResult<Uint8List> render(QrSymbol symbol, {QrStyle style = const QrStyle(), int size = 512}) =>
      QrRaster.render(symbol, style: style, size: size).map(_encode);

  /// Returns the PNG file of [image]. The file has the format of the image: gray, RGB or RGBA.
  ///
  /// The result is a [QrFailure] with [QrFailureReason.invalidImage] if the data of [image] does not agree with its
  /// size, its format or its row length.
  static QrResult<Uint8List> encode(QrImage image) {
    final QrImage(:width, :height, :data, :bytesPerRow, :pixelStride) = image;
    final isValid = width > 0 && height > 0 && pixelStride >= image.bytesPerPixel && bytesPerRow > 0;
    if (!isValid || data.length < (height - 1) * bytesPerRow + width * pixelStride) {
      return QrFailure(.invalidImage, 'the image of ${width}x$height does not agree with its data');
    }
    return QrSuccess(_encode(image));
  }
}

const _signature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];

Uint8List _encode(QrImage image) {
  final colorType = switch (image.format) {
    .grayscale => 0,
    .rgb => 2,
    .rgba => 6,
  };
  final header = ByteData(13)
    ..setUint32(0, image.width)
    ..setUint32(4, image.height)
    ..setUint8(8, 8)
    ..setUint8(9, colorType);
  final rows = _rowsOf(image);
  final file = BytesBuilder(copy: false)
    ..add(_signature)
    ..add(_chunk('IHDR', header.buffer.asUint8List()))
    ..add(_chunk('IDAT', _zlib(rows, distances: [image.bytesPerPixel, image.width * image.bytesPerPixel + 1])))
    ..add(_chunk('IEND', Uint8List(0)));
  return file.takeBytes();
}

/// Returns the rows of [image] with no padding, each after a filter byte of 0.
Uint8List _rowsOf(QrImage image) {
  final QrImage(:width, :height, :data, :bytesPerRow, :pixelStride) = image;
  final channels = image.bytesPerPixel;
  final rowLength = width * channels + 1;
  final rows = Uint8List(rowLength * height);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final from = y * bytesPerRow + x * pixelStride;
      rows.setRange(y * rowLength + 1 + x * channels, y * rowLength + 1 + (x + 1) * channels, data, from);
    }
  }
  return rows;
}

Uint8List _chunk(String type, Uint8List content) {
  final typeBytes = type.codeUnits;
  final chunk = ByteData(12 + content.length)..setUint32(0, content.length);
  final bytes = chunk.buffer.asUint8List()
    ..setAll(4, typeBytes)
    ..setAll(8, content);
  chunk.setUint32(8 + content.length, _crc32(bytes, start: 4, end: 8 + content.length));
  return bytes;
}

final Uint32List _crcTable = Uint32List.fromList([
  for (var n = 0; n < 256; n++) _crcOf(n),
]);

int _crcOf(int n) {
  var c = n;
  for (var k = 0; k < 8; k++) {
    c = c & 1 == 1 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
  }
  return c;
}

int _crc32(Uint8List bytes, {required int start, required int end}) {
  var crc = 0xFFFFFFFF;
  for (var i = start; i < end; i++) {
    crc = _crcTable[(crc ^ bytes[i]) & 0xFF] ^ (crc >> 8);
  }
  return crc ^ 0xFFFFFFFF;
}

/// Returns [data] as a zlib stream, with one deflate block of fixed Huffman codes.
///
/// The block repeats the bytes at each of the [distances] back, if they agree. For an image, these are the pixel at
/// the left and the pixel above.
Uint8List _zlib(Uint8List data, {required List<int> distances}) {
  final bits = _BitWriter()
    ..write(0x78, 8)
    ..write(0x01, 8)
    // The last block, with fixed Huffman codes.
    ..write(1, 1)
    ..write(1, 2);
  _writeBlock(bits, data, distances);
  bits
    ..writeLiteral(256)
    ..alignToByte();
  final adler = _adler32(data);
  return (bits.bytes..add([adler >> 24, (adler >> 16) & 0xFF, (adler >> 8) & 0xFF, adler & 0xFF])).takeBytes();
}

/// Writes each byte of [data] as a literal, or as a part of a match at one of the [distances].
void _writeBlock(_BitWriter bits, Uint8List data, List<int> distances) {
  var i = 0;
  while (i < data.length) {
    final (length, distance) = _longestMatch(data, i, distances);
    if (length >= _minMatch) {
      bits.writeMatch(length, distance);
      i += length;
    } else {
      bits.writeLiteral(data[i++]);
    }
  }
}

const _minMatch = 3;
const _maxMatch = 258;

/// Returns the longest run at [i] that repeats the bytes at one of the [distances] back, and the distance.
(int, int) _longestMatch(Uint8List data, int i, List<int> distances) {
  var (best, bestDistance) = (0, 0);
  final limit = (data.length - i).clamp(0, _maxMatch);
  for (final distance in distances) {
    if (distance > i) continue;
    var length = 0;
    while (length < limit && data[i + length] == data[i + length - distance]) {
      length++;
    }
    if (length > best) (best, bestDistance) = (length, distance);
  }
  return (best, bestDistance);
}

int _adler32(Uint8List data) {
  var (a, b) = (1, 0);
  for (final byte in data) {
    a = (a + byte) % 65521;
    b = (b + a) % 65521;
  }
  return (b << 16) | a;
}

// The tables of the lengths and the distances of the deflate format, RFC 1951, section 3.2.5.
const _lengthBases = [
  3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, //
];
const _lengthExtras = [0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5];
const _distanceBases = [
  1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, //
  6145, 8193, 12289, 16385, 24577,
];
const _distanceExtras = [
  0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13, //
];

/// Writes the bits of a deflate stream, from the low bit of each byte.
final class _BitWriter {
  final BytesBuilder bytes = BytesBuilder(copy: false);
  final List<int> _pending = [0, 0];

  /// Writes the low [count] bits of [value], from the low bit.
  void write(int value, int count) {
    var (buffer, used) = (_pending[0] | (value << _pending[1]), _pending[1] + count);
    while (used >= 8) {
      bytes.addByte(buffer & 0xFF);
      buffer >>= 8;
      used -= 8;
    }
    _pending
      ..[0] = buffer
      ..[1] = used;
  }

  /// Writes a Huffman code of [count] bits, from the high bit.
  void _writeCode(int code, int count) {
    var reversed = 0;
    for (var i = 0; i < count; i++) {
      reversed |= ((code >> i) & 1) << (count - 1 - i);
    }
    write(reversed, count);
  }

  /// Writes a literal byte, or the end of the block for 256, with the fixed Huffman codes.
  void writeLiteral(int symbol) {
    if (symbol < 144) return _writeCode(0x30 + symbol, 8);
    if (symbol < 256) return _writeCode(0x190 + symbol - 144, 9);
    if (symbol < 280) return _writeCode(symbol - 256, 7);
    _writeCode(0xC0 + symbol - 280, 8);
  }

  void writeMatch(int length, int distance) {
    if (length == _maxMatch) {
      writeLiteral(285);
    } else {
      final index = _lastIndexAtMost(_lengthBases, length);
      writeLiteral(257 + index);
      write(length - _lengthBases[index], _lengthExtras[index]);
    }
    final index = _lastIndexAtMost(_distanceBases, distance);
    _writeCode(index, 5);
    write(distance - _distanceBases[index], _distanceExtras[index]);
  }

  void alignToByte() {
    if (_pending[1] > 0) write(0, 8 - _pending[1]);
  }
}

int _lastIndexAtMost(List<int> bases, int value) {
  var index = 0;
  while (index + 1 < bases.length && bases[index + 1] <= value) {
    index++;
  }
  return index;
}
