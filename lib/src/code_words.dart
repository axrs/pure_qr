import 'dart:typed_data';

import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/format_info.dart';
import 'package:pure_qr/src/info.dart';
import 'package:pure_qr/src/painter.dart';
import 'package:pure_qr/src/rs.dart';

/// Reads the data of [code] and corrects its errors.
///
/// Throws an [Exception] if a block has more errors than the error correction can repair, or if there is no data.
Uint8List readData(Bitmap code, CodeInfo info) {
  final words = _readCodeWords(code, info);
  final rs = Rs(
    eccWords: QrInfo.capacity(version: info.version, ecc: info.ecc).words,
  );
  final data = Uint8List.fromList([
    for (final block in _splitBlocks(words, info)) ...rs.decode(block).take(block.length - rs.eccWords),
  ]);
  // The error correction accepts a code with only zeros. An area with the pattern of a mask, such as a checkerboard, has
  // them, but a code does not: it has a mode indicator or pad code words.
  if (data.every((word) => word == 0)) throw Exception('decode: the code has no data');
  return data;
}

/// Returns the code words in the order of the zigzag.
Uint8List _readCodeWords(Bitmap code, CodeInfo info) {
  final (:version, :mask, :ecc) = info;
  final words = Uint8List(QrInfo.capacity(version: version, ecc: ecc).total);
  var bit = 0;
  zigzag(
    tpl: drawTemplate(version: version, ecc: ecc, maskIdx: mask, test: true),
    maskIdx: mask,
    fn: (x, y, isInverted) {
      // Some versions have up to 7 modules more than the code words need.
      if (bit >> 3 < words.length && code.get(x: x, y: y) != isInverted) words[bit >> 3] |= 0x80 >> (bit & 7);
      bit++;
    },
  );
  return words;
}

/// Returns the blocks of [words], each with its data and then its error correction words.
///
/// This is the opposite of `Interleaver.encode`: the first word of each block comes first, then the second word of each
/// block, and so on.
List<Uint8List> _splitBlocks(Uint8List words, CodeInfo info) {
  final (words: eccWords, :numBlocks, :shortBlocks, :blockLen, capacity: _, :total) = QrInfo.capacity(
    version: info.version,
    ecc: info.ecc,
  );
  final eccStart = total - eccWords * numBlocks;
  return [
    for (var block = 0; block < numBlocks; block++)
      .fromList([
        for (var i = 0; i < blockLen; i++) words[i * numBlocks + block],
        // Only the long blocks have this word.
        if (block >= shortBlocks) words[blockLen * numBlocks + block - shortBlocks],
        for (var i = 0; i < eccWords; i++) words[eccStart + i * numBlocks + block],
      ]),
  ];
}
