import 'package:pure_codes/src/aztec/aztec_mode.dart';
import 'package:pure_codes/src/core/text_parts.dart';

/// The highest number of digits of a character set. A higher number is not a function.
const _maxSetDigits = 6;

/// Returns the text of the data [words] with [wordBits] bits, or `null` if they are not correct.
String? aztecTextOf(List<int> words, {required int wordBits}) {
  final bits = _bitsOf(words, wordBits);
  return bits == null ? null : joinParts(_partsOf(bits.iterator));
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
Iterable<TextPart> _partsOf(Iterator<int> bits) sync* {
  var (mode, base) = (AztecMode.upper, AztecMode.upper);
  for (var code = _take(bits, mode.width); code != null; code = _take(bits, mode.width)) {
    final change = mode.changes[code];
    if (change != null) {
      (mode, base) = (change.mode, change.isShift ? mode : change.mode);
      continue;
    }
    final TextPart? part = switch (code) {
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
TextPart? _readBinary(Iterator<int> bits) {
  final short = _take(bits, 5);
  final long = short == 0 ? _take(bits, 11) : 0;
  if (short == null || long == null) return null;
  final count = short == 0 ? long + 31 : short;
  final bytes = [for (var i = 0; i < count; i++) ?_take(bits, 8)];
  return bytes.length == count ? (bytes: bytes, characterSet: null) : null;
}

/// Reads FNC1, or the number of the character set of the next characters.
TextPart? _readFunction(Iterator<int> bits) {
  final count = _take(bits, 3);
  if (count == null) return null;
  if (count == 0) return (bytes: const [kFnc1], characterSet: null);
  if (count > _maxSetDigits) return kErrorPart;
  final digits = [for (var i = 0; i < count; i++) ?_take(bits, 4)];
  if (digits.length < count) return null;
  // The code of the digit 0 is 2.
  if (digits.any((code) => code < 2 || code > 11)) return kErrorPart;
  return (bytes: const [], characterSet: digits.fold<int>(0, (sum, code) => sum * 10 + code - 2));
}
