/// The code words that change the mode, or that give information.
abstract final class Pdf417Control {
  /// The start of characters, with two of them in a word. At the end of a code, it is also a word with no meaning.
  static const text = 900;

  /// The start of bytes. The number of bytes is not a multiple of 6.
  static const bytes = 901;

  /// The start of digits.
  static const digits = 902;

  /// The next word is one byte. After it, the text continues.
  static const oneByte = 913;

  /// The start of bytes. Their number is a multiple of 6.
  static const allBytes = 924;

  /// The next word is the number of a character set.
  static const characterSet = 927;

  /// The start of the information about a group of codes, at the end of the data.
  static const group = 928;
}

/// The four sets of characters. Each word has two values from 0 to 29.
enum Pdf417Set {
  /// The capitals and the space.
  capitals('ABCDEFGHIJKLMNOPQRSTUVWXYZ '),

  /// The small letters and the space.
  letters('abcdefghijklmnopqrstuvwxyz '),

  /// The digits and some other characters. The value 25 is a change of the set.
  mixed('0123456789&\r\t,:#-.\$/+%*=^\x00 '),

  /// The punctuation marks.
  marks(";<>@[\\]_`~!\r\t,:\n-.\$/\"|*()?{}'");

  const Pdf417Set(this.characters);

  /// The characters of the values from 0.
  final String characters;

  /// The value that changes from this set to [next], or `null` if this is not possible with one value.
  int? changeTo(Pdf417Set next) => switch ((this, next)) {
    (capitals || mixed, letters) => 27,
    (capitals || letters, mixed) => 28,
    (mixed, capitals) => 28,
    (mixed, marks) => 25,
    (marks, capitals) => 29,
    _ => null,
  };

  /// The value that changes to [other] for only one character, or `null` if this is not possible.
  int? shiftTo(Pdf417Set other) => switch ((this, other)) {
    (capitals || letters || mixed, marks) => 29,
    (letters, capitals) => 27,
    _ => null,
  };

  /// Returns the value of the character [code], or `null` if the set does not have it.
  int? valueOf(int code) {
    final value = code == 0 ? -1 : characters.indexOf(String.fromCharCode(code));
    return value < 0 ? null : value;
  }
}
