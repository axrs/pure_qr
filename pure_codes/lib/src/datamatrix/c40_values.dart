/// The value before a control character.
const kShift1 = 0;

/// The value before a punctuation mark.
const kShift2 = 1;

/// The value before a character of [C40Set.third].
const kShift3 = 2;

/// The value in the set of punctuation marks that adds 128 to the next character.
const kUpperShift = 30;

/// The value in the set of punctuation marks for the function FNC1.
const kC40Fnc1 = 27;

const _digits = '0123456789';
const _capitals = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
const _letters = 'abcdefghijklmnopqrstuvwxyz';

/// The characters of the values 3 to 39 in the mode C40, which is for capitals.
const _basicC40 = ' $_digits$_capitals';

/// The characters of the values 3 to 39 in the mode for lowercase letters.
const _basicText = ' $_digits$_letters';

/// The characters after [kShift2].
const kPunctuation = '!"#\$%&\'()*+,-./:;<=>?@[\\]^_';

const _thirdC40 = '`$_letters{|}~\x7F';
const _thirdText = '`$_capitals{|}~\x7F';

/// The two sets of characters whose values are in groups of three. Two words have a group.
enum C40Set {
  /// The set for capitals.
  capitals(_basicC40, _thirdC40),

  /// The set for lowercase letters.
  letters(_basicText, _thirdText);

  const C40Set(this.basic, this.third);

  /// The characters with one value. The first one has the value 3.
  final String basic;

  /// The characters after [kShift3].
  final String third;

  /// Returns the values of the character [code], from 0 to 255.
  List<int> valuesOf(int code) {
    if (code >= 128) return [kShift2, kUpperShift, ...valuesOf(code - 128)];
    if (code < 32) return [kShift1, code];
    final character = String.fromCharCode(code);
    if (basic.indexOf(character) case final value when value >= 0) return [value + 3];
    if (kPunctuation.indexOf(character) case final value when value >= 0) return [kShift2, value];
    return [kShift3, third.indexOf(character)];
  }
}
