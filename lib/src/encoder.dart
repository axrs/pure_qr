import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_qr/src/debug.dart';
import 'package:pure_qr/src/info.dart';
import 'package:pure_qr/src/rs.dart';
import 'package:pure_qr/src/segment.dart';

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
    final blocks = _splitBlocks(bytes);
    final rs = Rs(
      eccWords: QrInfo.capacity(version: version, ecc: ecc).words,
    );
    final data = interleaveBytes(blocks);
    final correction = interleaveBytes([for (final block in blocks) rs.encode(block)]);
    return Uint8List(data.length + correction.length)
      ..setAll(0, data)
      ..setAll(data.length, correction);
  }

  /// Splits [bytes] into the short blocks, and then the long blocks, which have one more byte.
  List<Uint8List> _splitBlocks(Uint8List bytes) {
    final (:numBlocks, :shortBlocks, :blockLen, words: _, capacity: _, total: _) = QrInfo.capacity(
      version: version,
      ecc: ecc,
    );
    final blocks = <Uint8List>[];
    var start = 0;
    for (var i = 0; i < numBlocks; i++) {
      final end = start + blockLen + (i < shortBlocks ? 0 : 1);
      // This is a copy, and not a view. See the note about views in GUIDELINES.md.
      blocks.add(bytes.sublist(start, end));
      start = end;
    }
    return blocks;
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
  final segment = Segment.encode(data, type: type, encoder: encoder ?? utf8ToBytes);
  final words = segment.toDataWords(version: version, ecc: ecc);
  qrLog(() => 'encodeBytes: total bytes to interleave: ${words.length}');
  return Interleaver(version: version, ecc: ecc).encode(words);
}
