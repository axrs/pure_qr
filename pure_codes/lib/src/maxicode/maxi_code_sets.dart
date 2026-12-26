/// The meaning of a value that is not a character.
///
/// The values are after the last byte, so that a list can have them and the characters.
abstract final class MaxiControl {
  /// The next value or the next 4 values are the number of a character set.
  static const characterSet = 256;

  /// The next 5 values are a number with 9 digits.
  static const number = 257;

  /// A value with no meaning.
  static const pad = 258;

  /// The next 2 characters are from the set A.
  static const twoFromA = 259;

  /// The next 3 characters are from the set A.
  static const threeFromA = 260;

  /// The set [set] is the set for all the next characters. The sets A to E have the numbers 0 to 4.
  static int latch(int set) => 270 + set;

  /// The next character is from the set [set].
  static int shift(int set) => 280 + set;
}

const _characterSet = MaxiControl.characterSet;
const _number = MaxiControl.number;
const _pad = MaxiControl.pad;

/// The controls that are the same in the sets A to D, from the value 27.
const _separators = [_characterSet, 0x1C, 0x1D, 0x1E, _number];

/// The 5 sets of 64 values: a byte, or a value of [MaxiControl].
final List<List<int>> kMaxiSets = [
  [13, ..._range(0x41, 26), ..._separators, 32, _pad, ..._range(0x22, 25), _shift(1), ..._shifts(2), _latch(1)],
  [
    ...[0x60, ..._range(0x61, 26), ..._separators, 0x7B, _pad, 0x7D, 0x7E, 0x7F],
    ...r';<=>?[\]^_ ,./:@!|'.codeUnits,
    ...[_pad, MaxiControl.twoFromA, MaxiControl.threeFromA, _pad, _shift(0), ..._shifts(2), _latch(0)],
  ],
  [
    ...[..._range(0xC0, 27), ..._separators, ..._range(0xDB, 5)],
    ...[0xAA, 0xAC, 0xB1, 0xB2, 0xB3, 0xB5, 0xB9, 0xBA, 0xBC, 0xBD, 0xBE, ..._range(0x80, 10)],
    ...[_latch(0), 32, _latch(2), _shift(3), _shift(4), _latch(1)],
  ],
  [
    ...[..._range(0xE0, 27), ..._separators, ..._range(0xFB, 5)],
    ...[0xA1, 0xA8, 0xAB, 0xAF, 0xB0, 0xB4, 0xB7, 0xB8, 0xBB, 0xBF, ..._range(0x8A, 11)],
    ...[_latch(0), 32, _shift(2), _latch(3), _shift(4), _latch(1)],
  ],
  [
    ...[..._range(0, 27), _characterSet, _pad, _pad, 0x1B, _number, 0x1C, 0x1D, 0x1E, 0x1F, 0x9F],
    ...[0xA0, 0xA2, 0xA3, 0xA4, 0xA5, 0xA6, 0xA7, 0xA9, 0xAD, 0xAE, 0xB6, ..._range(0x95, 10)],
    ...[_latch(0), 32, _shift(2), _shift(3), _latch(4), _latch(1)],
  ],
];

int _latch(int set) => MaxiControl.latch(set);

int _shift(int set) => MaxiControl.shift(set);

List<int> _shifts(int first) => [for (var set = first; set < 5; set++) _shift(set)];

List<int> _range(int first, int count) => [for (var i = 0; i < count; i++) first + i];

/// The value of each byte and of each control in each set.
final List<Map<int, int>> kMaxiValues = [
  for (final set in kMaxiSets)
    {
      for (final (value, meaning) in set.indexed.toList().reversed) meaning: value,
    },
];
