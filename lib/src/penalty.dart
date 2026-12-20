import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_qr/src/bitmap.dart';

// This file calculates the penalty of a mask (ISO/IEC 18004:2024 §7.8.3). The search for the best mask does this 8 times
// for each code. Thus the functions compare the 32 modules of a word at the same time. The bit 0 of a word is the left
// module. Each loop goes from the last word of a row to the first word, because a shift needs the bits of the next word.

const int _all = 0xFFFFFFFF;

/// Returns the penalty of a code. The bitmap [columns] is the transpose of [rows].
int penaltyOf({required Bitmap rows, required Bitmap columns}) =>
    _linePenalty(rows) + _linePenalty(columns) + _boxPenalty(rows) + _darkPenalty(rows);

/// Returns the penalty of the runs and of the finder-like patterns in the rows of [grid].
///
/// A run of `n` modules has a penalty of `n - 2` if `n` is 5 or more. Such a run has `n - 4` positions where the
/// subsequent 4 modules are the same.
int _linePenalty(Bitmap grid) {
  final Bitmap(valueWords: words, wordsPerRow: perRow) = grid;
  final sameMasks = _firstBits(grid.width - 1, perRow);
  final finderMasks = _firstBits(grid.width - 10, perRow);
  var penalty = 0;
  for (var base = (grid.height - 1) * perRow; base >= 0; base -= perRow) {
    var next = 0;
    var nextSame = 0;
    var nextLong = 0;
    for (var i = perRow - 1; i >= 0; i--) {
      final word = words[base + i];
      final same = ~(word ^ _shift(word, next, 1)) & sameMasks[i];
      final long = same & _shift(same, nextSame, 1) & _shift(same, nextSame, 2) & _shift(same, nextSame, 3);
      final ends = long & ~_shift(long, nextLong, 1);
      penalty += _count(long) + 2 * _count(ends) + 40 * _count(_finders(word, next) & finderMasks[i]);
      next = word;
      nextSame = same;
      nextLong = long;
    }
  }
  return penalty;
}

/// Returns the positions where the pattern `10111010000` or `00001011101` starts.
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

/// Returns the penalty of the blocks of 2 x 2 modules with the same color.
int _boxPenalty(Bitmap grid) {
  final words = grid.valueWords;
  final perRow = grid.wordsPerRow;
  final masks = _firstBits(grid.width - 1, perRow);
  var boxes = 0;
  for (var base = (grid.height - 2) * perRow; base >= 0; base -= perRow) {
    var next = 0;
    var nextBelow = 0;
    for (var i = perRow - 1; i >= 0; i--) {
      final word = words[base + i];
      final below = words[base + perRow + i];
      final different = (word ^ _shift(word, next, 1)) | (below ^ _shift(below, nextBelow, 1)) | (word ^ below);
      boxes += _count(~different & masks[i]);
      next = word;
      nextBelow = below;
    }
  }
  return 3 * boxes;
}

/// Returns the penalty of the proportion of dark modules: 10 for each step of 5% away from 50%.
int _darkPenalty(Bitmap grid) {
  final words = grid.valueWords;
  var dark = 0;
  for (var i = grid.height * grid.wordsPerRow - 1; i >= 0; i--) {
    dark += _count(words[i]);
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
@pragma('vm:prefer-inline')
int _shift(int word, int next, int count) => (word >> count) | ((next << (32 - count)) & _all);

/// Returns the number of bits that are set in [word].
@pragma('vm:prefer-inline')
int _count(int word) {
  final pairs = word - ((word >> 1) & 0x55555555);
  final nibbles = (pairs & 0x33333333) + ((pairs >> 2) & 0x33333333);
  final bytes = (nibbles + (nibbles >> 4)) & 0x0F0F0F0F;
  final halves = bytes + (bytes >> 8);
  return (halves + (halves >> 16)) & 0x3F;
}
