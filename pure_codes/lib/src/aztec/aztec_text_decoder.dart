import 'dart:convert';

import 'package:pure_codes/src/aztec/aztec_mode.dart';

/// The character for the function FNC1, as in GS1 data.
const _fnc1 = 0x1D;

/// The number of the character set UTF-8.
const _utf8Set = 26;

/// The highest number of digits of a character set. A higher number is not a function.
const _maxSetDigits = 6;

/// A part of a text: the bytes of some characters, or the number of the character set of the next characters.
///
/// A part with no bytes and no number is an error.
typedef _Part = ({List<int> bytes, int? characterSet});

const _Part _error = (bytes: [], characterSet: null);

/// Returns the text of the data [words] with [wordBits] bits, or `null` if they are not correct.
String? aztecTextOf(List<int> words, {required int wordBits}) {
  final bits = _bitsOf(words, wordBits);
  if (bits == null) return null;
  final texts = <String>[];
  final bytes = <int>[];
  int? characterSet;
  for (final part in _partsOf(bits.iterator)) {
    if (part.characterSet case final next?) {
      texts.add(_decode(bytes, characterSet));
      bytes.clear();
      characterSet = next;
    } else if (part.bytes.isEmpty) {
      return null;
    }
    bytes.addAll(part.bytes);
  }
  return [...texts, _decode(bytes, characterSet)].join();
}

/// Returns the text of [bytes].
///
/// Many encoders write UTF-8 and do not say so. A text in Latin-1 is almost never correct UTF-8.
String _decode(List<int> bytes, int? characterSet) {
  if (characterSet == _utf8Set) return utf8.decode(bytes, allowMalformed: true);
  try {
    return utf8.decode(bytes);
  } on FormatException {
    return latin1.decode(bytes);
  }
}

/// Removes the bits that the encoder added. Returns `null` if a word has only one color, which is not permitted.
List<int>? _bitsOf(List<int> words, int wordBits) {
  final bits = <int>[];
  final last = (1 << wordBits) - 1;
  for (final word in words) {
    if (word == 0 || word == last) return null;
    final isStuffed = word == 1 || word == last - 1;
    for (var i = wordBits - 1; i >= (isStuffed ? 1 : 0); i--) {
      bits.add((word >> i) & 1);
    }
  }
  return bits;
}

/// Reads the codes one after the other. The last bits can be a part of a code, with no meaning.
Iterable<_Part> _partsOf(Iterator<int> bits) sync* {
  var (mode, base) = (AztecMode.upper, AztecMode.upper);
  for (var code = _take(bits, mode.width); code != null; code = _take(bits, mode.width)) {
    final change = mode.changes[code];
    if (change != null) {
      (mode, base) = (change.mode, change.isShift ? mode : change.mode);
      continue;
    }
    final _Part? part = switch (code) {
      kAztecBinary when mode.hasBinary => _readBinary(bits),
      0 when mode == .punct => _readFunction(bits),
      _ => (bytes: mode.texts[code].codeUnits, characterSet: null),
    };
    if (part == null) return;
    yield part;
    mode = base;
  }
}

/// Returns the value of the next [count] bits, or `null` if there are not so many.
int? _take(Iterator<int> bits, int count) {
  var value = 0;
  for (var i = 0; i < count; i++) {
    if (!bits.moveNext()) return null;
    value = value << 1 | bits.current;
  }
  return value;
}

/// Reads a group of bytes. Returns `null` if the group is not complete.
_Part? _readBinary(Iterator<int> bits) {
  final short = _take(bits, 5);
  final long = short == 0 ? _take(bits, 11) : 0;
  if (short == null || long == null) return null;
  final count = short == 0 ? long + 31 : short;
  final bytes = [for (var i = 0; i < count; i++) ?_take(bits, 8)];
  return bytes.length == count ? (bytes: bytes, characterSet: null) : null;
}

/// Reads FNC1, or the number of the character set of the next characters.
_Part? _readFunction(Iterator<int> bits) {
  final count = _take(bits, 3);
  if (count == null) return null;
  if (count == 0) return (bytes: const [_fnc1], characterSet: null);
  if (count > _maxSetDigits) return _error;
  final digits = [for (var i = 0; i < count; i++) ?_take(bits, 4)];
  if (digits.length < count) return null;
  // The code of the digit 0 is 2.
  if (digits.any((code) => code < 2 || code > 11)) return _error;
  return (bytes: const [], characterSet: digits.fold<int>(0, (sum, code) => sum * 10 + code - 2));
}
