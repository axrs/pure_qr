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
final List<Uint32List> _rowMasks = [for (final pattern in patterns) _packMask(pattern)];

/// The same as [_rowMasks], for the transpose of a code.
final List<Uint32List> _columnMasks = [for (final pattern in patterns) _packMask((x, y) => pattern(y, x))];

Uint32List _packMask(MaskPattern pattern) {
  final words = Uint32List(_maskRows * _maskWords);
  for (var y = 0; y < _maskRows; y++) {
    for (var x = 0; x < 32 * _maskWords; x++) {
      if (pattern(x, y)) words[y * _maskWords + (x >> 5)] |= 1 << (x & 31);
    }
  }
  return words;
}

/// Returns the data modules of [template] that each mask inverts. The function patterns do not change.
List<Uint32List> rowMasksOf(Bitmap template) => [for (final mask in _rowMasks) _limitToData(mask, template)];

/// The same as [rowMasksOf], for the transpose of a code. The [template] is equal to its transpose.
List<Uint32List> columnMasksOf(Bitmap template) => [for (final mask in _columnMasks) _limitToData(mask, template)];

Uint32List _limitToData(Uint32List mask, Bitmap template) {
  final Bitmap(:height, :tailMask, wordsPerRow: perRow, definedWords: defined) = template;
  return .fromList([
    for (var y = 0; y < height; y++)
      for (var i = 0; i < perRow; i++)
        mask[y % _maskRows * _maskWords + i % _maskWords] &
            ~defined[y * perRow + i] &
            (i == perRow - 1 ? tailMask : 0xFFFFFFFF),
  ]);
}

/// Returns [values] with the modules of [mask] inverted.
///
/// The [values] can be a buffer that is longer than the code.
Uint32List applyMask(Uint32List values, Uint32List mask) {
  final result = Uint32List(mask.length);
  for (var i = 0; i < result.length; i++) {
    result[i] = values[i] ^ mask[i];
  }
  return result;
}
