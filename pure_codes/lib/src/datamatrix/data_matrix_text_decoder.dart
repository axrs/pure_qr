import 'package:pure_codes/src/core/text_parts.dart';
import 'package:pure_codes/src/datamatrix/c40_values.dart';
import 'package:pure_codes/src/datamatrix/data_matrix_words.dart';

/// The start and the end of the messages that have a short form.
const _macroStart = '[)>\x1E0';
const _macroEnd = '\x1E\x04';

/// The characters of the first values of the set ANSI X12. The capitals follow them.
const _x12 = '\r*> 0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ';

/// The value that returns from EDIFACT to ASCII.
const _edifactEnd = 31;

/// A part of the text, and the position of the word after it. The part is `null` if the words add no text.
typedef _Read = ({TextPart? part, int next});

TextPart? _textOf(List<int> bytes) => bytes.isEmpty ? null : partOf(bytes);

/// Returns the text of the data [words], or `null` if they are not correct.
String? dataMatrixTextOf(List<int> words) => joinParts(_partsOf(words));

/// Reads the parts one after the other. Each mode returns to ASCII at its end.
Iterable<TextPart> _partsOf(List<int> words) sync* {
  // As the first word, FNC1 shows that the text is GS1 data. It is not a part of the text.
  var i = words.firstOrNull == DataMatrixWord.fnc1 ? 1 : 0;
  final isMacro = words.firstOrNull == DataMatrixWord.macro05 || words.firstOrNull == DataMatrixWord.macro06;
  while (i < words.length && words[i] != DataMatrixWord.pad) {
    final read = _readAt(words, i);
    if (read.part case final part?) yield part;
    i = read.next;
  }
  if (isMacro) yield partOf(_macroEnd.codeUnits);
}

const _Read _error = (part: kErrorPart, next: 1 << 30);

_Read _readAt(List<int> words, int i) {
  final next = i + 1;
  return switch (words[i]) {
    DataMatrixWord.c40 => _readTriples(words, next, C40Set.capitals),
    DataMatrixWord.text => _readTriples(words, next, C40Set.letters),
    DataMatrixWord.x12 => _readTriples(words, next, null),
    DataMatrixWord.binary => _readBinary(words, next),
    DataMatrixWord.edifact => _readEdifact(words, next),
    DataMatrixWord.characterSet => _readCharacterSet(words, next),
    _ => _readCharacter(words, i),
  };
}

/// Reads a word that does not change the mode.
_Read _readCharacter(List<int> words, int i) {
  final next = i + 1;
  return switch (words[i]) {
    DataMatrixWord.append => (part: null, next: next + 3),
    DataMatrixWord.program => (part: null, next: next),
    DataMatrixWord.fnc1 => (part: partOf(const [kFnc1]), next: next),
    DataMatrixWord.macro05 when i == 0 => (part: partOf('${_macroStart}5\x1D'.codeUnits), next: next),
    DataMatrixWord.macro06 when i == 0 => (part: partOf('${_macroStart}6\x1D'.codeUnits), next: next),
    // The encoder can write the return to ASCII at the end, also if it is not necessary.
    DataMatrixWord.unlatch when next == words.length => (part: null, next: next),
    DataMatrixWord.upperShift when next < words.length && words[next] >= 1 && words[next] <= 128 => (
      part: partOf([words[next] + 127]),
      next: next + 1,
    ),
    >= 1 && <= 128 && final word => (part: partOf([word - 1]), next: next),
    >= DataMatrixWord.digits && < DataMatrixWord.digits + 100 && final word => (
      part: partOf('${word - DataMatrixWord.digits}'.padLeft(2, '0').codeUnits),
      next: next,
    ),
    _ => _error,
  };
}

/// Reads the groups of three values, which have two words each. Without a [set], the values are those of ANSI X12.
_Read _readTriples(List<int> words, int start, C40Set? set) {
  final values = <int>[];
  var i = start;
  for (; i + 1 < words.length && words[i] != DataMatrixWord.unlatch; i += 2) {
    final value = 256 * words[i] + words[i + 1] - 1;
    if (value < 0 || value >= 64000) return _error;
    values.addAll([value ~/ 1600, value ~/ 40 % 40, value % 40]);
  }
  if (i < words.length && words[i] == DataMatrixWord.unlatch) i++;
  if (set == null) return (part: _textOf([for (final value in values) _x12.codeUnitAt(value)]), next: i);
  final bytes = _charactersOf(values, set);
  return bytes == null ? _error : (part: _textOf(bytes), next: i);
}

/// Returns the characters of [values], or `null` if a value is not permitted.
List<int>? _charactersOf(List<int> values, C40Set set) {
  final bytes = <int>[];
  var (shift, isUpper) = (-1, false);
  for (final value in values) {
    if (shift < 0 && value <= kShift3) {
      shift = value;
      continue;
    }
    final isShifted = shift == kShift2;
    shift = isShifted && value == kUpperShift ? -1 : shift;
    if (isShifted && value == kUpperShift) {
      isUpper = true;
      continue;
    }
    final code = _codeOf(value, shift, set);
    if (code == null) return null;
    bytes.add(isUpper ? code + 128 : code);
    (shift, isUpper) = (-1, false);
  }
  return bytes;
}

int? _codeOf(int value, int shift, C40Set set) {
  int? at(String characters, int index) => index < characters.length ? characters.codeUnitAt(index) : null;
  return switch (shift) {
    kShift1 => value < 32 ? value : null,
    kShift2 => value == kC40Fnc1 ? kFnc1 : at(kPunctuation, value),
    kShift3 => at(set.third, value),
    _ => at(set.basic, value - 3),
  };
}

/// Reads groups of 4 characters in 3 words. If there are only one or two words, they are ASCII.
_Read _readEdifact(List<int> words, int start) {
  final bytes = <int>[];
  var i = start;
  for (; i + 2 < words.length; i += 3) {
    final group = words[i] << 16 | words[i + 1] << 8 | words[i + 2];
    for (var k = 0; k < 4; k++) {
      final value = (group >> (18 - 6 * k)) & 0x3F;
      if (value == _edifactEnd) return (part: _textOf(bytes), next: i + (k < 3 ? k + 1 : 3));
      bytes.add(value < 32 ? value + 64 : value);
    }
  }
  return (part: _textOf(bytes), next: i);
}

/// Reads a group of bytes. The length 0 means that the group goes to the end.
_Read _readBinary(List<int> words, int start) {
  int byteAt(int i) => (words[i] - pseudoRandomOf(i + 1, factor: 149, limit: 255)) & 0xFF;
  if (start >= words.length) return _error;
  final short = byteAt(start);
  final isLong = short >= 250;
  final first = start + (isLong ? 2 : 1);
  if (first > words.length) return _error;
  final count = short == 0 ? words.length - first : (isLong ? 250 * (short - 249) + byteAt(start + 1) : short);
  if (first + count > words.length) return _error;
  return (part: _textOf([for (var i = first; i < first + count; i++) byteAt(i)]), next: first + count);
}

/// Reads the number of a character set, which has one, two or three words.
_Read _readCharacterSet(List<int> words, int start) {
  if (start + 2 >= words.length && !(start < words.length && words[start] <= 127)) return _error;
  final first = words[start];
  final (value, count) = switch (first) {
    <= 127 => (first - 1, 1),
    <= 191 => (127 + (first - 128) * 254 + words[start + 1] - 1, 2),
    _ => (16383 + ((first - 192) * 254 + words[start + 1] - 1) * 254 + words[start + 2] - 1, 3),
  };
  return value < 0 ? _error : (part: (bytes: const [], characterSet: value), next: start + count);
}
