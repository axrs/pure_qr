import 'dart:convert';
import 'dart:typed_data';

import 'package:pure_codes/src/core/text_parts.dart';
import 'package:pure_codes/src/pdf417/pdf417_words.dart';

/// The smallest number of digits for which the mode for digits is shorter.
const _minDigits = 13;

/// The smallest number of characters for which the change from bytes to characters is shorter.
const _minText = 5;

/// The largest number of digits in one number, and the number of words for it.
const _digitGroup = 44;

/// The modes of the encoder.
enum _Mode { text, bytes, digits }

/// Returns the code words for [text], without the word for their number. A text that is not only ASCII is in UTF-8.
List<int> pdf417WordsOf(String text) {
  final bytes = utf8.encode(text);
  final words = <int>[
    if (bytes.any((byte) => byte >= 128)) ...const [Pdf417Control.characterSet, kUtf8Set],
  ];
  // A code starts in the mode for characters.
  var mode = _Mode.text;
  for (var start = 0; start < bytes.length;) {
    final (mode: next, :end) = _segmentAt(bytes, start);
    final part = Uint8List.sublistView(bytes, start, end);
    words.addAll(switch (next) {
      .text => [if (mode != .text) Pdf417Control.text, ..._textWords(part)],
      .digits => [Pdf417Control.digits, ..._digitWords(part)],
      .bytes => [part.length % 6 == 0 ? Pdf417Control.allBytes : Pdf417Control.bytes, ..._byteWords(part)],
    });
    (mode, start) = (next, end);
  }
  return words;
}

/// Returns the mode for the bytes from [start], and the end of the part with this mode.
({_Mode mode, int end}) _segmentAt(Uint8List bytes, int start) {
  final digits = _countFrom(bytes, start, _isDigit);
  if (digits >= _minDigits) return (mode: .digits, end: start + digits);
  int textFrom(int i) {
    var end = i;
    while (end < bytes.length && _isText(bytes[end]) && _countFrom(bytes, end, _isDigit) < _minDigits) {
      end++;
    }
    return end - i;
  }

  final count = textFrom(start);
  if (count >= _minText || start + count == bytes.length) return (mode: .text, end: start + count);
  var end = start + 1;
  while (end < bytes.length && textFrom(end) < _minText && _countFrom(bytes, end, _isDigit) < _minDigits) {
    end++;
  }
  return (mode: .bytes, end: end);
}

int _countFrom(Uint8List bytes, int start, bool Function(int byte) isPart) {
  var end = start;
  while (end < bytes.length && isPart(bytes[end])) {
    end++;
  }
  return end - start;
}

bool _isDigit(int byte) => byte >= 0x30 && byte <= 0x39;

bool _isText(int byte) => Pdf417Set.values.any((set) => set.valueOf(byte) != null);

/// Returns the words with 44 digits or less in 15 words or less. Each number has a 1 before its digits.
Iterable<int> _digitWords(Uint8List digits) sync* {
  for (var start = 0; start < digits.length; start += _digitGroup) {
    final group = digits.skip(start).take(_digitGroup);
    var number = BigInt.parse('1${String.fromCharCodes(group)}');
    final words = <int>[];
    while (number > BigInt.zero) {
      words.add((number % BigInt.from(900)).toInt());
      number ~/= BigInt.from(900);
    }
    yield* words.reversed;
  }
}

/// Returns 5 words for each 6 bytes, and one word for each of the other bytes.
Iterable<int> _byteWords(Uint8List bytes) sync* {
  final full = bytes.length - bytes.length % 6;
  for (var start = 0; start < full; start += 6) {
    // The number has 48 bits, so do the division by hand. Then the numbers also have the correct values in JavaScript.
    var digits = bytes.sublist(start, start + 6).toList();
    final words = <int>[];
    for (var i = 0; i < 5; i++) {
      var rest = 0;
      digits = [
        for (final digit in digits)
          () {
            final value = rest * 256 + digit;
            rest = value % 900;
            return value ~/ 900;
          }(),
      ];
      words.add(rest);
    }
    yield* words.reversed;
  }
  yield* bytes.skip(full);
}

/// The values for the start of a text: the last [values], and the path before them.
final class _Path {
  _Path(_Path this.previous, this.values) : length = previous.length + values.length;

  const _Path.start() : previous = null, values = const [], length = 0;

  final _Path? previous;
  final List<int> values;
  final int length;
}

/// Returns the words for characters, with the smallest number of values.
Iterable<int> _textWords(Uint8List text) sync* {
  var paths = <Pdf417Set, _Path>{.capitals: const _Path.start()};
  for (final code in text) {
    paths = _next(_withChanges(paths), code);
  }
  final best = paths.values.reduce((a, b) => b.length < a.length ? b : a);
  final steps = [for (_Path? path = best; path != null; path = path.previous) path.values];
  final values = [for (final step in steps.reversed) ...step];
  // A change of the set at the end has no effect.
  if (values.length.isOdd) values.add(29);
  for (var i = 0; i < values.length; i += 2) {
    yield 30 * values[i] + values[i + 1];
  }
}

/// Adds [path] if there is no shorter one for the same set.
void _add(Map<Pdf417Set, _Path> paths, Pdf417Set set, _Path path) {
  final known = paths[set];
  if (known == null || path.length < known.length) paths[set] = path;
}

/// Adds the paths that change the set. Two changes one after the other can be necessary.
Map<Pdf417Set, _Path> _withChanges(Map<Pdf417Set, _Path> paths) {
  final all = {...paths};
  for (var round = 0; round < 3; round++) {
    for (final MapEntry(key: set, value: path) in all.entries.toList()) {
      for (final next in Pdf417Set.values) {
        if (set.changeTo(next) case final value?) _add(all, next, _Path(path, [value]));
      }
    }
  }
  return all;
}

/// Returns the paths after the character [code].
Map<Pdf417Set, _Path> _next(Map<Pdf417Set, _Path> paths, int code) {
  final after = <Pdf417Set, _Path>{};
  for (final MapEntry(key: set, value: path) in paths.entries) {
    if (set.valueOf(code) case final value?) _add(after, set, _Path(path, [value]));
    for (final other in Pdf417Set.values) {
      final (shift, value) = (set.shiftTo(other), other.valueOf(code));
      if (shift != null && value != null) _add(after, set, _Path(path, [shift, value]));
    }
  }
  return after;
}
