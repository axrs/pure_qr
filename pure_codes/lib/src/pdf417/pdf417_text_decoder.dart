import 'package:pure_codes/src/core/text_parts.dart';
import 'package:pure_codes/src/pdf417/pdf417_words.dart';

/// The largest number of words for one group of digits.
const _digitGroup = 15;

/// Some bytes, and the position of the word after them. The bytes are `null` for an error.
typedef _Read = ({List<int>? bytes, int next});

/// Returns the text of the data [words], without the word for their number. Returns `null` if they are not correct.
String? pdf417TextOf(List<int> words) => joinParts(_partsOf(words));

Iterable<TextPart> _partsOf(List<int> words) sync* {
  for (var i = 0; i < words.length;) {
    final word = words[i];
    // The information about a group of codes comes after the text.
    if (word == Pdf417Control.group) return;
    if (word == Pdf417Control.characterSet) {
      yield i + 1 < words.length ? (bytes: const [], characterSet: words[i + 1]) : kErrorPart;
      i += 2;
      continue;
    }
    final (:bytes, :next) = _readAt(words, i);
    if (bytes == null) yield kErrorPart;
    if (bytes != null && bytes.isNotEmpty) yield partOf(bytes);
    i = next;
  }
}

_Read _readAt(List<int> words, int i) => switch (words[i]) {
  < 900 => _readText(words, i),
  Pdf417Control.text => _readText(words, i + 1),
  Pdf417Control.bytes => _readBytes(words, i + 1, isFull: false),
  Pdf417Control.allBytes => _readBytes(words, i + 1, isFull: true),
  Pdf417Control.digits => _readDigits(words, i + 1),
  _ => (bytes: null, next: words.length),
};

/// Reads the characters to the next change of the mode. The first set has the capitals.
_Read _readText(List<int> words, int start) {
  final reader = _TextReader();
  var i = start;
  for (; i < words.length; i++) {
    final word = words[i];
    if (word < 900) {
      reader
        ..add(word ~/ 30)
        ..add(word % 30);
    } else if (word == Pdf417Control.oneByte && i + 1 < words.length && words[i + 1] < 256) {
      reader.bytes.add(words[++i]);
    } else {
      break;
    }
  }
  return (bytes: reader.isCorrect ? reader.bytes : null, next: i);
}

/// Changes the values of a text to characters.
final class _TextReader {
  final List<int> bytes = [];

  /// The set, and the set for only the next value.
  final List<Pdf417Set> _sets = [.capitals];
  final List<Pdf417Set> _shift = [];
  final List<int> _errors = [];

  /// `true` if each value was permitted.
  bool get isCorrect => _errors.isEmpty;

  void add(int value) {
    final set = _shift.isEmpty ? _sets.last : _shift.removeLast();
    final isShift = !identical(set, _sets.last);
    if (value < set.characters.length && set.characters[value] != '\x00') {
      bytes.add(set.characters.codeUnitAt(value));
      return;
    }
    // After a shift, the value can only be a character. At the end of a text, the last value has no meaning.
    final next = Pdf417Set.values.where((other) => set.changeTo(other) == value).firstOrNull;
    final shifted = Pdf417Set.values.where((other) => set.shiftTo(other) == value).firstOrNull;
    if (next != null && !isShift) {
      _sets.add(next);
    } else if (shifted != null && !isShift) {
      _shift.add(shifted);
    } else {
      _errors.add(value);
    }
  }
}

/// Reads the bytes to the next change of the mode: 6 bytes for each 5 words.
///
/// If the number of bytes [isFull], it is a multiple of 6. If not, the last words, from 1 to 5, have one byte each.
_Read _readBytes(List<int> words, int start, {required bool isFull}) {
  final end = _endOf(words, start);
  final bytes = <int>[];
  var i = start;
  while (i + 5 <= end && (isFull || i + 5 < end)) {
    final group = _bytesOf(words.sublist(i, i + 5));
    if (group == null) return (bytes: null, next: end);
    bytes.addAll(group);
    i += 5;
  }
  for (; i < end; i++) {
    if (words[i] > 255) return (bytes: null, next: end);
    bytes.add(words[i]);
  }
  return (bytes: bytes, next: end);
}

/// Returns the 6 bytes of 5 words, with the calculation by hand because the number has 48 bits.
List<int>? _bytesOf(List<int> words) {
  final bytes = List.filled(6, 0);
  for (final word in words) {
    var carry = word;
    for (var k = 5; k >= 0; k--) {
      final value = bytes[k] * 900 + carry;
      bytes[k] = value % 256;
      carry = value ~/ 256;
    }
    if (carry > 0) return null;
  }
  return bytes;
}

_Read _readDigits(List<int> words, int start) {
  final end = _endOf(words, start);
  final bytes = <int>[];
  for (var i = start; i < end; i += _digitGroup) {
    var number = BigInt.zero;
    for (final word in words.sublist(i, i + _digitGroup < end ? i + _digitGroup : end)) {
      number = number * BigInt.from(900) + BigInt.from(word);
    }
    final digits = '$number';
    if (!digits.startsWith('1')) return (bytes: null, next: end);
    bytes.addAll(digits.codeUnits.skip(1));
  }
  return (bytes: bytes, next: end);
}

/// Returns the position of the next word that changes the mode.
int _endOf(List<int> words, int start) {
  final end = words.indexWhere((word) => word >= 900, start);
  return end < 0 ? words.length : end;
}
