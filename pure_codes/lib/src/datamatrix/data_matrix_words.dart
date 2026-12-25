/// The words with a function in the mode ASCII, which is the first mode of each code.
abstract final class DataMatrixWord {
  /// The end of the text. The words after it have no meaning.
  static const pad = 129;

  /// The first word for two digits. The word is this number plus the value of the digits.
  static const digits = 130;

  /// The change to the set for capitals.
  static const c40 = 230;

  /// The start of a group of bytes.
  static const binary = 231;

  /// The function FNC1. As the first word, it shows that the text is GS1 data.
  static const fnc1 = 232;

  /// The start of the 3 words that show the position of the code in a group of codes.
  static const append = 233;

  /// The text is a command for the scanner.
  static const program = 234;

  /// Adds 128 to the next character.
  static const upperShift = 235;

  /// The short form of the start and the end of a message, for two kinds of message.
  static const macro05 = 236;

  /// See [macro05].
  static const macro06 = 237;

  /// The change to the set ANSI X12.
  static const x12 = 238;

  /// The change to the set for lowercase letters.
  static const text = 239;

  /// The change to the set EDIFACT.
  static const edifact = 240;

  /// The start of the number of a character set.
  static const characterSet = 241;

  /// The return to ASCII from the sets with groups of three values.
  static const unlatch = 254;
}

/// Returns a number from 1 to [limit] that depends on the [position] of a word. The first word has the position 1.
///
/// The standard adds it to some words, so that the code has no areas with only one color.
int pseudoRandomOf(int position, {required int factor, required int limit}) => factor * position % limit + 1;
