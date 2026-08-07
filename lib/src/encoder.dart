import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:dart_pmqr/src/debug.dart';
import 'package:dart_pmqr/src/gf.dart';
import 'package:dart_pmqr/src/info.dart';

/// Encodes [str] as UTF-8 bytes; the default encoder for [encodeBytes].
Uint8List utf8ToBytes(String str) => .fromList(utf8.encode(str));

/// Interleaves [blocks] byte by byte: the first byte of every block, then
/// the second byte of every block, and so on (ISO/IEC 18004:2024 §7.6).
Uint8List interleaveBytes(List<Uint8List> blocks) {
  var maxLen = 0;
  var totalLen = 0;
  for (final block in blocks) {
    maxLen = math.max(maxLen, block.length);
    totalLen += block.length;
  }

  final result = Uint8List(totalLen);
  var idx = 0;
  for (var i = 0; i < maxLen; i++) {
    for (final block in blocks) {
      if (i < block.length) {
        result[idx++] = block[i];
      }
    }
  }
  return result;
}

/// QR block interleaver / deinterleaver.
class Interleaver {
  /// Creates an interleaver for the given [version] and [ecc] level.
  const Interleaver({required this.version, required this.ecc});

  /// QR code version (1..40).
  final int version;

  /// Error correction level.
  final ErrorCorrection ecc;

  /// Splits [bytes] into Reed-Solomon blocks, computes their error
  /// correction codewords, and returns the interleaved data followed by
  /// the interleaved error correction bytes.
  Uint8List encode(Uint8List bytes) {
    final cap = QrInfo.capacity(version: version, ecc: ecc);
    final rs = Rs(eccWords: cap.words);

    final blocks = <Uint8List>[];
    final eccBlocks = <Uint8List>[];

    var offset = 0;
    for (var i = 0; i < cap.numBlocks; i++) {
      final isShort = i < cap.shortBlocks;
      final len = cap.blockLen + (isShort ? 0 : 1);
      final block = bytes.sublist(offset, offset + len);
      blocks.add(block);
      eccBlocks.add(rs.encode(block));
      offset += len;
    }

    final resBlocks = interleaveBytes(blocks);
    final resECC = interleaveBytes(eccBlocks);

    final res = Uint8List(resBlocks.length + resECC.length)
      ..setAll(0, resBlocks)
      ..setAll(resBlocks.length, resECC);
    return res;
  }
}

/// Main entry point for QR encoding.
///
/// Encodes [data] using mode [type] for the given [version] and [ecc]
/// level, adds terminator and padding bits, and returns the interleaved
/// data plus error correction bytes ready to be drawn.
///
/// A custom byte [encoder] may be supplied for [EncodingType.byte] payloads
/// (defaults to [utf8ToBytes]).
///
/// Throws an [UnsupportedError] for unsupported modes ([EncodingType.kanji],
/// [EncodingType.eci]) and an [Exception] if the payload exceeds the
/// capacity of the chosen version and level.
Uint8List encodeBytes({
  required int version,
  required ErrorCorrection ecc,
  required String data,
  required EncodingType type,
  Uint8List Function(String)? encoder,
}) {
  qrLog(() => 'encodeBytes(version: $version, ecc: $ecc, type: $type)');
  final effectiveEncoder = encoder ?? utf8ToBytes;
  final encoded = StringBuffer();
  var dataLen = data.length;

  if (type == .numeric) {
    final t = QrInfo.decodeAlphabet(alphabet: QrInfo.numericAlphabet, input: data);
    final n = t.length;
    for (var i = 0; i < n - 2; i += 3) {
      encoded.write(QrInfo.bin(t[i] * 100 + t[i + 1] * 10 + t[i + 2], 10));
    }
    if (n % 3 == 1) {
      encoded.write(QrInfo.bin(t[n - 1], 4));
    } else if (n % 3 == 2) {
      encoded.write(QrInfo.bin(t[n - 2] * 10 + t[n - 1], 7));
    }
  } else if (type == .alphanumeric) {
    final t = QrInfo.decodeAlphabet(alphabet: QrInfo.alphanumericAlphabet, input: data);
    final n = t.length;
    for (var i = 0; i < n - 1; i += 2) {
      encoded.write(QrInfo.bin(t[i] * 45 + t[i + 1], 11));
    }
    if (n.isOdd) {
      encoded.write(QrInfo.bin(t[n - 1], 6));
    }
  } else if (type == .byte) {
    final utf8Bytes = effectiveEncoder(data);
    dataLen = utf8Bytes.length;
    for (final b in utf8Bytes) {
      encoded.write(QrInfo.bin(b, 8));
    }
  } else {
    throw UnsupportedError('Encoding type $type not supported yet');
  }

  final cap = QrInfo.capacity(version: version, ecc: ecc);
  final lenBits = QrInfo.bin(dataLen, QrInfo.lengthBits(version: version, type: type));
  final modeBits = QrInfo.modeBits[type]!;

  final bitsBuffer = StringBuffer()..write(modeBits + lenBits + encoded.toString());
  qrLogVerbose('encodeBytes: bitstream length before padding: ${bitsBuffer.length}');

  if (bitsBuffer.length > cap.capacity) {
    qrLog(() => 'encodeBytes: capacity overflow: bits=${bitsBuffer.length} capacity=${cap.capacity}');
    throw Exception('Capacity overflow: bits=${bitsBuffer.length} capacity=${cap.capacity}');
  }

  // Terminator
  final terminatorLen = math.min(4, cap.capacity - bitsBuffer.length);
  bitsBuffer.write('0' * terminatorLen);

  // Pad to byte
  if (bitsBuffer.length % 8 != 0) {
    bitsBuffer.write('0' * (8 - (bitsBuffer.length % 8)));
  }

  // Padding until capacity
  const paddingPattern = '1110110000010001';
  var padIdx = 0;
  while (bitsBuffer.length < cap.capacity) {
    bitsBuffer.write(paddingPattern[padIdx % paddingPattern.length]);
    padIdx++;
  }

  // Convert bitstring to bytes
  final byteList = <int>[];
  for (var i = 0; i < bitsBuffer.length; i += 8) {
    final bits = bitsBuffer.toString();
    byteList.add(int.parse(bits.substring(i, i + 8), radix: 2));
  }

  qrLog(() => 'encodeBytes: total bytes to interleave: ${byteList.length}');
  final bytes = Uint8List.fromList(byteList);
  return Interleaver(version: version, ecc: ecc).encode(bytes);
}
