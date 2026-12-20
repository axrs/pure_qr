import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_qr/src/bitmap.dart';

// This file calculates the penalty of a mask (ISO/IEC 18004:2024 §7.8.3). The search for the best mask does this 8 times
// for each code. Thus the functions compare the 32 modules of a word at the same time. The bit 0 of a word is the left
// module. Each loop goes from the last word of a row to the first word, because a shift needs the bits of the next word.

const int _all = 0xFFFFFFFF;

/// Returns the penalty of a code. The bitmap [columns] is the transpose of [rows].
int penaltyOf({required Bitmap rows, required Bitmap columns}) =>
    _linePenalty(rows, boxWeight: 3) + _linePenalty(columns, boxWeight: 0) + _darkPenalty(rows);

/// Returns the penalty of the runs and of the finder-like patterns in the rows of [grid].
///
/// A run of `n` modules has a penalty of `n - 2` if `n` is 5 or more. Such a run has `n - 4` positions where the
/// subsequent 4 modules are the same.
///
/// The result also has [boxWeight] for each block of 2 x 2 modules with the same color. The blocks are the same in the
/// two directions, so only one direction needs a weight.
int _linePenalty(Bitmap grid, {required int boxWeight}) {
  final Bitmap(valueWords: words, wordsPerRow: perRow, :width) = grid;
  final masks = _masks[width] ??= (same: _firstBits(width - 1, perRow), finders: _firstBits(width - 10, perRow));
  // The modules of the row below that are equal to the module on their right. The last row has no row below.
  final sameBelow = Uint32List(perRow);
  var below = 0;
  var penalty = 0;
  for (var base = (grid.height - 1) * perRow; base >= 0; base -= perRow, below = perRow) {
    penalty += _rowPenalty(words, masks, base: base, below: below, sameBelow: sameBelow, boxWeight: boxWeight);
  }
  return penalty;
}

/// The positions in a row that have a module on their right, and the positions where a finder-like pattern can start.
typedef _RowMasks = ({Uint32List same, Uint32List finders});

/// The masks for each width.
final Map<int, _RowMasks> _masks = {};

/// Returns the penalty of the row that starts at the word [base], and writes its values to [sameBelow] for the next row.
int _rowPenalty(
  Uint32List words,
  _RowMasks masks, {
  required int base,
  required int below,
  required Uint32List sameBelow,
  required int boxWeight,
}) {
  var (next, nextSame, nextLong, penalty) = (0, 0, 0, 0);
  for (var i = sameBelow.length - 1; i >= 0; i--) {
    final word = words[base + i];
    final same = ~(word ^ _shift(word, next, 1)) & masks.same[i];
    final long = same & _shift(same, nextSame, 1) & _shift(same, nextSame, 2) & _shift(same, nextSame, 3);
    final ends = long & ~_shift(long, nextLong, 1);
    final boxes = same & sameBelow[i] & ~(word ^ words[base + below + i]);
    final finders = _finders(word, next) & masks.finders[i];
    if (long != 0) penalty += _sumBytes(_countInBytes(long) + 2 * _countInBytes(ends));
    if (boxes != 0) penalty += boxWeight * _sumBytes(_countInBytes(boxes));
    if (finders != 0) penalty += 40 * _sumBytes(_countInBytes(finders));
    sameBelow[i] = same;
    (next, nextSame, nextLong) = (word, same, long);
  }
  return penalty;
}

/// Returns the positions where the pattern `10111010000` or `00001011101` starts. The bits after the first 32 bits have no
/// meaning.
@pragma('vm:prefer-inline')
int _finders(int word, int next) {
  final b2 = _shift(word, next, 2);
  final b3 = _shift(word, next, 3);
  final b7 = _shift(word, next, 7);
  final b8 = _shift(word, next, 8);
  final b10 = _shift(word, next, 10);
  // The two patterns have the same modules at the positions 1, 4, 5, 6 and 9.
  final common =
      _shift(word, next, 4) &
      _shift(word, next, 6) &
      ~(_shift(word, next, 1) | _shift(word, next, 5) | _shift(word, next, 9));
  return common & ((word & b2 & b3 & ~(b7 | b8 | b10)) | (b7 & b8 & b10 & ~(word | b2 | b3)));
}

/// Returns the penalty of the proportion of dark modules: 10 for each step of 5% away from 50%.
int _darkPenalty(Bitmap grid) {
  final words = grid.valueWords;
  var dark = 0;
  for (var i = grid.height * grid.wordsPerRow - 1; i >= 0; i--) {
    dark += _sumBytes(_countInBytes(words[i]));
  }
  final total = grid.width * grid.height;
  final steps = (((dark * 100 - total * 50).abs() - total * 5) / (total * 5)).ceil();
  return 10 * math.max(0, steps);
}

/// Returns the words of a row in which only the first [count] bits are set.
Uint32List _firstBits(int count, int words) {
  final masks = Uint32List(words);
  for (var i = 0; i < words; i++) {
    final bits = (count - 32 * i).clamp(0, 32);
    masks[i] = bits == 32 ? _all : (1 << bits) - 1;
  }
  return masks;
}

/// Moves each module [count] positions to the left. The empty positions get the modules of the word [next].
///
/// The bits after the first 32 bits have no meaning. The caller removes them with one mask at the end.
@pragma('vm:prefer-inline')
int _shift(int word, int next, int count) => (word >> count) | (next << (32 - count));

/// Returns the number of bits that are set in each of the 4 bytes of [word].
@pragma('vm:prefer-inline')
int _countInBytes(int word) {
  final pairs = word - ((word >> 1) & 0x55555555);
  final nibbles = (pairs & 0x33333333) + ((pairs >> 2) & 0x33333333);
  return (nibbles + (nibbles >> 4)) & 0x0F0F0F0F;
}

/// Returns the sum of the 4 bytes of [word]. The sum must be less than 256.
@pragma('vm:prefer-inline')
int _sumBytes(int word) {
  final halves = word + (word >> 16);
  return (halves + (halves >> 8)) & 0xFF;
}
