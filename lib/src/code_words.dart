import 'dart:typed_data';

import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/code_layout.dart';
import 'package:pure_qr/src/format_info.dart';
import 'package:pure_qr/src/info.dart';
import 'package:pure_qr/src/masks.dart';
import 'package:pure_qr/src/rs.dart';

/// Reads the data of [code] and corrects its errors.
///
/// Throws an [Exception] if a block has more errors than the error correction can repair, or if there is no data.
Uint8List readData(Bitmap code, CodeInfo info) {
  final words = _readCodeWords(code, info);
  final rs = Rs(
    eccWords: QrInfo.capacity(version: info.version, ecc: info.ecc).words,
  );
  final blocks = _splitBlocks(words, info);
  final data = Uint8List(words.length - blocks.length * rs.eccWords);
  var position = 0;
  for (final block in blocks) {
    final end = position + block.length - rs.eccWords;
    data.setRange(position, end, rs.decode(block));
    position = end;
  }
  // The error correction accepts a code with only zeros. An area with the pattern of a mask, such as a checkerboard, has
  // them, but a code does not: it has a mode indicator or pad code words.
  if (data.every((word) => word == 0)) throw Exception('decode: the code has no data');
  return data;
}

/// Returns the code words in the order of the zigzag.
Uint8List _readCodeWords(Bitmap code, CodeInfo info) {
  final CodeLayout(:template, :positions) = .of(version: info.version);
  final modules = Uint32List(template.valueWords.length);
  writeMasked(template, code.valueWords, masks: rowMasks[info.mask], out: modules);
  final words = Uint8List(QrInfo.capacity(version: info.version, ecc: info.ecc).total);
  // Some versions have up to 7 modules more than the code words need.
  for (var i = 0, next = 0; i < words.length; i++) {
    var word = 0;
    for (var bit = 0; bit < 8; bit++) {
      final position = positions[next++];
      word = word << 1 | (modules[position >> 5] >> (position & 31)) & 1;
    }
    words[i] = word;
  }
  return words;
}

/// Returns the blocks of the words [all], each with its data and then its error correction words.
///
/// This is the opposite of `Interleaver.encode`: the first word of each block comes first, then the second word of each
/// block, and so on.
List<Uint8List> _splitBlocks(Uint8List all, CodeInfo info) {
  final capacity = QrInfo.capacity(version: info.version, ecc: info.ecc);
  return [for (var block = 0; block < capacity.numBlocks; block++) _readBlock(all, capacity, block)];
}

/// The result of [QrInfo.capacity].
typedef _Capacity = ({int words, int numBlocks, int shortBlocks, int blockLen, int capacity, int total});

Uint8List _readBlock(Uint8List all, _Capacity capacity, int block) {
  final (words: eccWords, :numBlocks, :shortBlocks, :blockLen, capacity: _, :total) = capacity;
  // Only the long blocks have one more word of data.
  final isLong = block >= shortBlocks;
  final length = isLong ? blockLen + 1 : blockLen;
  final words = Uint8List(length + eccWords);
  for (var i = 0; i < blockLen; i++) {
    words[i] = all[i * numBlocks + block];
  }
  if (isLong) words[blockLen] = all[blockLen * numBlocks + block - shortBlocks];
  final eccStart = total - eccWords * numBlocks;
  for (var i = 0; i < eccWords; i++) {
    words[length + i] = all[eccStart + i * numBlocks + block];
  }
  return words;
}
