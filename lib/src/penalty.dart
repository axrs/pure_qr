import 'dart:math' as math;
import 'dart:typed_data';

// This file calculates the penalty of a mask (ISO/IEC 18004:2024 §7.8.3). The search for the best mask does this 8 times
// for each code. Thus the functions compare the 32 modules of a word at the same time. The bit 0 of a word is the left
// module. Each loop goes from the last word of a row to the first word, because a shift needs the bits of the next word.

const int _all = 0xFFFFFFFF;

/// The packed rows of a code, and the modules that a mask inverts. The bits after the last module are 0.
typedef MaskedCode = ({int width, int height, Uint32List values, Uint32List mask});

/// Returns the penalty of a code. The code [columns] is the transpose of [rows].
///
/// The function applies the mask while it reads the code. This is faster than a copy of the code for each mask.
int penaltyOf({required MaskedCode rows, required MaskedCode columns}) =>
    _linePenalty(rows, boxWeight: 3) + _linePenalty(columns, boxWeight: 0) + _darkPenalty(rows);

/// Returns the penalty of the runs and of the finder-like patterns in the rows of [code].
///
/// A run of `n` modules has a penalty of `n - 2` if `n` is 5 or more. Such a run has `n - 4` positions where the
/// subsequent 4 modules are the same.
///
/// The result also has [boxWeight] for each block of 2 x 2 modules with the same color. The blocks are the same in the
/// two directions, so only one direction needs a weight.
int _linePenalty(MaskedCode code, {required int boxWeight}) {
  final (:width, :height, values: _, mask: _) = code;
  final perRow = (width + 31) >> 5;
  final limits = _limits[width] ??= (same: _firstBits(width - 1, perRow), finders: _firstBits(width - 10, perRow));
  if (perRow == 1) return _smallLinePenalty(code, limits, boxWeight: boxWeight);
  // The last row has no row below.
  final below = (words: Uint32List(perRow), same: Uint32List(perRow));
  var penalty = 0;
  for (var base = (height - 1) * perRow; base >= 0; base -= perRow) {
    penalty += _rowPenalty(code, limits, below, base: base, boxWeight: boxWeight);
  }
  return penalty;
}

/// The positions in a row that have a module on their right, and the positions where a finder-like pattern can start.
typedef _Limits = ({Uint32List same, Uint32List finders});

/// The limits for each width.
final Map<int, _Limits> _limits = {};

/// The modules of a row, and the modules that are equal to the module on their right.
typedef _Row = ({Uint32List words, Uint32List same});

/// Returns the penalty of the row that starts at the word [base], and writes the row to [below] for the next call.
int _rowPenalty(MaskedCode code, _Limits limits, _Row below, {required int base, required int boxWeight}) {
  final (width: _, height: _, :values, :mask) = code;
  var (next, nextSame, nextLong, nextCenters, penalty) = (0, 0, 0, 0, 0);
  for (var i = below.words.length - 1; i >= 0; i--) {
    final word = values[base + i] ^ mask[base + i];
    final same = ~(word ^ _shift(word, next, 1)) & limits.same[i];
    final long = same & _shift(same, nextSame, 1) & _shift(same, nextSame, 2) & _shift(same, nextSame, 3);
    final boxes = same & below.same[i] & ~(word ^ below.words[i]);
    final centers = _centersOf(word, same, nextSame);
    final light = centers == 0 ? 0 : centers & _startsOfLight(same, nextSame);
    final finders = (light | _endsOfLight(word, same, nextSame) & _shift(centers, nextCenters, 4)) & limits.finders[i];
    if (long != 0) penalty += _sumBytes(_countInBytes(long) + 2 * _countInBytes(long & ~_shift(long, nextLong, 1)));
    if (boxes != 0) penalty += boxWeight * _sumBytes(_countInBytes(boxes));
    if (finders != 0) penalty += 40 * _sumBytes(_countInBytes(finders));
    below.words[i] = word;
    below.same[i] = same;
    (next, nextSame, nextLong, nextCenters) = (word, same, long, centers);
  }
  return penalty;
}

/// Does the same as [_rowPenalty] for all the rows of a code with a maximum of 32 modules in a row.
///
/// Such a row has no next word, so this is faster for the versions 1 to 3.
int _smallLinePenalty(MaskedCode code, _Limits limits, {required int boxWeight}) {
  final (width: _, :height, :values, :mask) = code;
  final sameLimit = limits.same.first;
  final finderLimit = limits.finders.first;
  var (below, sameBelow, penalty) = (0, 0, 0);
  for (var y = height - 1; y >= 0; y--) {
    final word = values[y] ^ mask[y];
    final same = ~(word ^ word >> 1) & sameLimit;
    final pairs = same & same >> 1;
    final long = pairs & pairs >> 2;
    final boxes = same & sameBelow & ~(word ^ below);
    final centers = word & pairs >> 2 & ~(same | same >> 1 | same >> 4 | same >> 5);
    final light = centers & pairs >> 7 & same >> 9 & ~(same >> 6);
    final finders = (light | pairs & same >> 2 & centers >> 4 & ~(word | same >> 3)) & finderLimit;
    penalty += _sumBytes(
      _countInBytes(long) + 2 * _countInBytes(long & ~(long >> 1)) + boxWeight * _countInBytes(boxes),
    );
    if (finders != 0) penalty += 40 * _sumBytes(_countInBytes(finders));
    (below, sameBelow) = (word, same);
  }
  return penalty;
}

/// Returns the positions where the sequence `1011101` starts. Its modules change the color at each step, but not in the
/// middle.
@pragma('vm:prefer-inline')
int _centersOf(int word, int same, int nextSame) =>
    word &
    _shift(same, nextSame, 2) &
    _shift(same, nextSame, 3) &
    ~(same | _shift(same, nextSame, 1) | _shift(same, nextSame, 4) | _shift(same, nextSame, 5));

/// Returns the positions of 4 light modules with a dark module after them.
@pragma('vm:prefer-inline')
int _endsOfLight(int word, int same, int nextSame) =>
    same & _shift(same, nextSame, 1) & _shift(same, nextSame, 2) & ~(word | _shift(same, nextSame, 3));

/// Returns the positions with 4 equal modules after the next 7 modules, and with a change of the color before them.
@pragma('vm:prefer-inline')
int _startsOfLight(int same, int nextSame) =>
    _shift(same, nextSame, 7) & _shift(same, nextSame, 8) & _shift(same, nextSame, 9) & ~_shift(same, nextSame, 6);

/// Returns the penalty of the proportion of dark modules: 10 for each step of 5% away from 50%.
int _darkPenalty(MaskedCode code) {
  final (:width, :height, :values, :mask) = code;
  var dark = 0;
  for (var i = 0; i < mask.length; i++) {
    dark += _sumBytes(_countInBytes(values[i] ^ mask[i]));
  }
  final total = width * height;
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
