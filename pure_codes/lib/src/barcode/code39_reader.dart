import 'package:pure_codes/src/barcode/line_elements.dart';
import 'package:pure_codes/src/barcode/line_reading.dart';
import 'package:pure_codes/src/barcode/two_width_matcher.dart';
import 'package:pure_codes/src/barcode/two_width_table.dart';

/// The smallest light area before and after a code, in modules.
const _minQuiet = 5;

/// The largest space between two characters, in modules.
const _maxGap = 5;

/// The largest width of a wide element, in modules.
const _maxWide = 3.5;

/// The smallest number of characters of a Codabar, with the letters at its ends. A shorter one can be a part of a picture.
const _minCodabar = 5;

/// A kind of code: its characters, and the values that can be at the start and at the end.
typedef _Alphabet = ({String characters, List<List<bool>> patterns, int firstGuard});

final _Alphabet _code39 = (characters: kCode39Characters, patterns: kCode39Patterns, firstGuard: 43);

final _Alphabet _codabar = (characters: kCodabarCharacters, patterns: kCodabarPatterns, firstGuard: 16);

/// Reads the Code 39 whose first bar is the element [first]. Returns `null` if there is no code that is correct.
LineReading? readCode39(LineElements elements, int first) {
  final read = _read(elements, first, _code39);
  if (read == null || read.text.length < 3) return null;
  final text = read.text.substring(1, read.text.length - 1);
  return (format: .code39, text: text, first: first, count: read.count);
}

/// Reads the Codabar whose first bar is the element [first]. Returns `null` if there is no code that is correct.
LineReading? readCodabar(LineElements elements, int first) {
  final read = _read(elements, first, _codabar);
  if (read == null || read.text.length < _minCodabar) return null;
  return (format: .codabar, text: read.text, first: first, count: read.count);
}

/// Reads the characters from the start to the next character that can be the end.
({String text, int count})? _read(LineElements elements, int first, _Alphabet alphabet) {
  final (:characters, :patterns, :firstGuard) = alphabet;
  final size = patterns.first.length;
  if (first + 3 * (size + 1) > elements.length) return null;
  // This test is fast, and it removes almost all the positions. A character has 3 wide elements at the start of a code.
  final modules = size + 3 * (_maxWide - 1);
  if (elements.widthOf(first - 1) * modules < _minQuiet * elements.spanOf(first, size)) return null;
  for (var start = firstGuard; start < patterns.length; start++) {
    final matcher = TwoWidthMatcher.of(elements, first, patterns[start]);
    if (matcher == null || elements.widthOf(first - 1) < _minQuiet * matcher.module) continue;
    final values = _valuesFrom(matcher, elements, first, alphabet: alphabet);
    if (values == null || values.first != start) continue;
    final text = values.map((value) => characters[value]).join();
    return (text: text, count: values.length * (size + 1) - 1);
  }
  return null;
}

/// Returns the values from the element [first] to the end. Returns `null` if there is an error before the end.
List<int>? _valuesFrom(TwoWidthMatcher matcher, LineElements elements, int first, {required _Alphabet alphabet}) {
  final (characters: _, :patterns, :firstGuard) = alphabet;
  final size = patterns.first.length;
  final values = <int>[];
  var scale = 1.0;
  // A character needs an element after it: a space before the next character, or the quiet zone.
  for (var i = first; i + size < elements.length; i += size + 1) {
    final found = matcher.match(patterns, i, scale: scale);
    if (found == null) return null;
    values.add(found.index);
    scale = found.scale;
    final space = elements.widthOf(i + size) / matcher.module / scale;
    if (values.length > 1 && found.index >= firstGuard) return space >= _minQuiet ? values : null;
    if (space > _maxGap) return null;
  }
  return null;
}
