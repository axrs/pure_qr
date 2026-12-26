import 'package:pure_codes/src/barcode/two_width_table.dart';

/// The number of modules of a wide element. The standards permit 2 to 3, and 3 is the easiest to read.
const _wide = 3;

List<int> _widthsOf(Iterable<bool> pattern) => [for (final isWide in pattern) isWide ? _wide : 1];

/// Returns the widths of a Code 39 for [text], or `null` if the format does not have one of the characters.
List<int>? code39WidthsOf(String text) =>
    text.isEmpty || text.contains('*') ? null : _joined('*$text*', kCode39Characters, kCode39Patterns);

/// Returns [text] with the letters A to D for the start and the end of a Codabar, or `null` if it is not correct.
///
/// If the text has no such letters, it gets an A at the two ends.
String? codabarTextOf(String text) {
  final full = RegExp(r'^[0-9\-$:/.+]+$').hasMatch(text) ? 'A${text}A' : text;
  return RegExp(r'^[A-D][0-9\-$:/.+]+[A-D]$').hasMatch(full) ? full : null;
}

/// Returns the widths of a Codabar for the text from [codabarTextOf].
List<int>? codabarWidthsOf(String text) => _joined(text, kCodabarCharacters, kCodabarPatterns);

/// Returns the characters with a thin space between them.
List<int>? _joined(String text, String characters, List<List<bool>> patterns) {
  final widths = <int>[];
  for (final character in text.split('')) {
    final value = characters.indexOf(character);
    if (value < 0) return null;
    widths.addAll([if (widths.isNotEmpty) 1, ..._widthsOf(patterns[value])]);
  }
  return widths;
}

/// Returns the widths of an Interleaved 2 of 5 for an even number of [digits].
List<int> itfWidthsOf(String digits) => [
  ...const [1, 1, 1, 1],
  for (var i = 0; i + 1 < digits.length; i += 2)
    for (var k = 0; k < 5; k++)
      for (final digit in [digits[i], digits[i + 1]]) kItfPatterns[int.parse(digit)][k] ? _wide : 1,
  ...const [_wide, 1, 1],
];
