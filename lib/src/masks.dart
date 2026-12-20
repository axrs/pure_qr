import 'dart:typed_data';

import 'package:pure_qr/src/bitmap.dart';

/// A mask condition: returns `true` if the module at ([x], [y]) should be
/// inverted.
typedef MaskPattern = bool Function(int x, int y);

/// The eight QR mask patterns (ISO/IEC 18004:2024 §7.8.2 Table 10),
/// indexed by mask pattern reference 0..7.
final List<MaskPattern> patterns = [
  (x, y) => (x + y).isEven,
  (x, y) => y.isEven,
  (x, y) => x % 3 == 0,
  (x, y) => (x + y) % 3 == 0,
  (x, y) => (y ~/ 2 + x ~/ 3).isEven,
  (x, y) => ((x * y) % 2) + ((x * y) % 3) == 0,
  (x, y) => (((x * y) % 2) + ((x * y) % 3)).isEven,
  (x, y) => (((x + y) % 2) + ((x * y) % 3)).isEven,
];

// Each mask repeats after 12 modules in the two directions. Thus 12 rows of 3 words (96 modules) describe all of it.
const int _maskRows = 12;
const int _maskWords = 3;

/// The modules that each mask inverts, 32 modules in a word.
final List<Uint32List> rowMasks = [for (final pattern in patterns) _packMask(pattern)];

/// The same as [rowMasks], for the transpose of a code.
final List<Uint32List> columnMasks = [for (final pattern in patterns) _packMask((x, y) => pattern(y, x))];

Uint32List _packMask(MaskPattern pattern) {
  final words = Uint32List(_maskRows * _maskWords);
  for (var y = 0; y < _maskRows; y++) {
    for (var x = 0; x < 32 * _maskWords; x++) {
      if (pattern(x, y)) words[y * _maskWords + (x >> 5)] |= 1 << (x & 31);
    }
  }
  return words;
}

/// Writes the [values] of a code to [out], and inverts the data modules that the mask selects.
///
/// The argument [masks] is an element of [rowMasks] or [columnMasks]. The data modules are those that [template] does not
/// define.
void writeMasked(Bitmap template, Uint32List values, {required Uint32List masks, required Uint32List out}) {
  final Bitmap(:height, :tailMask, wordsPerRow: perRow, definedWords: defined) = template;
  var index = 0;
  for (var y = 0; y < height; y++) {
    final base = y % _maskRows * _maskWords;
    for (var i = 0, word = 0; i < perRow; i++, index++) {
      final tail = i == perRow - 1 ? tailMask : 0xFFFFFFFF;
      out[index] = values[index] ^ (masks[base + word] & ~defined[index] & tail);
      word = word == _maskWords - 1 ? 0 : word + 1;
    }
  }
}
