import 'package:pure_codes/src/barcode/data_bar_bits.dart';

/// The character that ends an element with a variable length.
const _separator = '\u001D';

/// The punctuation marks of the mode for letters and digits, from the value 58.
const _marks = '*,-./';

/// The punctuation marks of the mode for all the characters, from the value 232.
const _allMarks = '!"%&\'()*+,-./:;<=>?_ ';

/// The three modes for a text. A text starts in the mode for digits.
enum _Mode { digits, capitals, all }

/// Adds [text] to the bits of [writer]. Returns `false` if the format does not have one of its characters.
///
/// Before the last digit of a text with an odd number, the quantity of space in the symbol is important. The function
/// [spaceAfter] returns the number of bits to the end of the symbol, if the text needs a number of bits.
bool writeGeneral(BitWriter writer, String text, {required int Function(int bits) spaceAfter}) {
  var mode = _Mode.digits;
  for (var i = 0; i < text.length;) {
    final next = _modeAt(text, i, mode);
    if (next == null) return false;
    if (next != mode) _writeChange(writer, mode, next);
    if (next == .digits) {
      _writeDigits(writer, text, i, spaceAfter: spaceAfter);
      i += 2;
    } else {
      _writeCharacter(writer, text[i], next);
      i++;
    }
    // After a separator, the mode is the one for digits.
    mode = text[i > text.length ? text.length - 1 : i - 1] == _separator ? .digits : next;
  }
  _writePadding(writer, isDigits: mode == .digits, space: spaceAfter(writer.bits.length));
  return true;
}

/// Writes the two digits from [i], or the last one.
void _writeDigits(BitWriter writer, String text, int i, {required int Function(int bits) spaceAfter}) {
  final first = _digitOf(text[i]);
  if (i + 1 < text.length) {
    writer.add(11 * first + _digitOf(text[i + 1]) + 8, 7);
  } else {
    final space = spaceAfter(writer.bits.length + 4) + 4;
    space <= 6 ? writer.add(first + 1, 4) : writer.add(11 * first + 18, 7);
  }
}

int _digitOf(String character) => character == _separator ? 10 : int.parse(character);

bool _isDigit(String character) => character.compareTo('0') >= 0 && character.compareTo('9') <= 0;

bool _isCapital(String character) => character.compareTo('A') >= 0 && character.compareTo('Z') <= 0;

bool _isSmall(String character) => character.compareTo('a') >= 0 && character.compareTo('z') <= 0;

/// Returns the mode for the character [i] of [text], or `null` if no mode has it.
_Mode? _modeAt(String text, int i, _Mode mode) {
  bool isNumber(int k) => k < text.length && (_isDigit(text[k]) || text[k] == _separator);
  var digits = 0;
  while (isNumber(i + digits)) {
    digits++;
  }
  final isEnd = i + digits == text.length;
  if (mode == .digits && (digits >= 2 || (digits == 1 && isEnd && text[i] != _separator))) return mode;
  // To go to the mode for digits needs 3 bits, and to go back needs 4.
  if (mode != .digits && (digits >= 6 || (digits >= 4 && isEnd)) && text[i] != _separator) return .digits;
  if (digits > 0) return mode == .digits ? .capitals : mode;
  final character = text[i];
  if (_isCapital(character) || _marks.contains(character)) {
    return mode == .all && !_isLongCapital(text, i) ? .all : .capitals;
  }
  return _isSmall(character) || _allMarks.contains(character) ? .all : null;
}

/// Returns `true` if the 6 characters from [i] do not need the mode for all the characters.
bool _isLongCapital(String text, int i) {
  final end = i + 6;
  if (end > text.length) return false;
  return text.substring(i, end).split('').every((c) => _isDigit(c) || _isCapital(c) || _marks.contains(c));
}

void _writeChange(BitWriter writer, _Mode mode, _Mode next) {
  if (mode == .digits) writer.add(0, 4);
  if (mode != .digits && next == .digits) writer.add(0, 3);
  if (next == .all || (mode == .all && next == .capitals)) writer.add(4, 5);
}

void _writeCharacter(BitWriter writer, String character, _Mode mode) {
  final code = character.codeUnitAt(0);
  if (character == _separator) {
    writer.add(15, 5);
  } else if (_isDigit(character)) {
    writer.add(code - 0x30 + 5, 5);
  } else if (mode == .capitals) {
    writer.add(_isCapital(character) ? code - 0x41 + 32 : _marks.indexOf(character) + 58, 6);
  } else if (_isCapital(character) || _isSmall(character)) {
    writer.add(_isCapital(character) ? code - 0x41 + 64 : code - 0x61 + 90, 7);
  } else {
    writer.add(_allMarks.indexOf(character) + 232, 8);
  }
}

void _writePadding(BitWriter writer, {required bool isDigits, required int space}) {
  final padding = [
    if (isDigits) ...const [0, 0, 0, 0],
    for (var i = 0; i <= space ~/ 5; i++) ...const [0, 0, 1, 0, 0],
  ];
  writer.bits.addAll(padding.take(space));
}

/// Returns the text of the bits that are left in [source], or `null` if they are not correct.
String? readGeneral(BitSource source) {
  final text = StringBuffer();
  var mode = _Mode.digits;
  while (source.remaining > 0) {
    final (:part, :next) = mode == .digits ? _readDigits(source) : _readCharacter(source, mode);
    if (part == null) return null;
    text.write(part);
    mode = next;
  }
  final result = text.toString();
  // A digit at the end that has no other digit has a separator.
  return result.endsWith(_separator) ? result.substring(0, result.length - 1) : result;
}

typedef _Part = ({String? part, _Mode next});

_Part _readDigits(BitSource source) {
  if (source.remaining < 7) {
    final value = source.remaining < 4 ? 0 : source.peek(4);
    source.read(source.remaining);
    return (part: value == 0 ? '' : (value > 10 ? null : '${value - 1}'), next: .digits);
  }
  if (source.peek(4) == 0) {
    source.read(4);
    return (part: '', next: .capitals);
  }
  final value = source.read(7) - 8;
  String digit(int value) => value == 10 ? _separator : '$value';
  return (part: value < 0 ? null : digit(value ~/ 11) + digit(value % 11), next: .digits);
}

_Part _readCharacter(BitSource source, _Mode mode) {
  // The end of the padding can be shorter than a character.
  if (source.remaining < 5) {
    source.read(source.remaining);
    return (part: '', next: mode);
  }
  if (source.peek(3) == 0) {
    source.read(3);
    return (part: '', next: .digits);
  }
  final short = source.peek(5);
  if (short <= 15) {
    source.read(5);
    if (short == 4) return (part: '', next: mode == .all ? .capitals : .all);
    if (short == 15) return (part: _separator, next: .digits);
    return (part: short < 5 ? null : '${short - 5}', next: mode);
  }
  return (part: mode == .capitals ? _capitalOf(source.read(6)) : _characterOf(source), next: mode);
}

String? _capitalOf(int value) => switch (value) {
  < 58 => String.fromCharCode(0x41 + value - 32),
  < 63 => _marks[value - 58],
  _ => null,
};

String? _characterOf(BitSource source) {
  final value = source.peek(7);
  if (value < 116) {
    source.read(7);
    return String.fromCharCode(value < 90 ? 0x41 + value - 64 : 0x61 + value - 90);
  }
  final mark = source.read(8) - 232;
  return mark < 0 || mark >= _allMarks.length ? null : _allMarks[mark];
}
