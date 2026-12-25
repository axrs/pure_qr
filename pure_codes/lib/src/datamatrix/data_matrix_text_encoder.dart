import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_codes/src/core/text_parts.dart';
import 'package:pure_codes/src/datamatrix/c40_values.dart';
import 'package:pure_codes/src/datamatrix/data_matrix_words.dart';

/// The largest number of bytes in a group whose length has one word.
const _maxShortBinary = 249;

/// The cost of a word. A value of the sets with three values in two words has the cost 2.
const _wordCost = 3;

/// A mode of the encoder: ASCII without a `set`, or a set with groups of three values.
///
/// The `phase` is the number of values in the group that is not complete.
typedef _Mode = ({C40Set? set, int phase});

const _Mode _ascii = (set: null, phase: 0);

/// The codes for the start of a text. Each path has the codes that it adds to the path [previous].
final class _Path {
  _Path(this.previous, {this.words = const [], this.values = const [], this.binary})
    : cost =
          (previous?.cost ?? 0) +
          _wordCost * (words.length + (binary == null ? 0 : _binaryLengthOf(binary.$2 - binary.$1))) +
          2 * values.length;

  final _Path? previous;

  /// The words of ASCII, or the word that changes the mode.
  final List<int> words;

  /// The values of a set with groups of three.
  final List<int> values;

  /// The start and the end of a group of bytes.
  final (int, int)? binary;

  final int cost;
}

/// Returns the number of words of a group of [count] bytes.
int _binaryLengthOf(int count) => count + (count > _maxShortBinary ? 3 : 2);

/// Returns the words for [text], with the smallest possible number of words.
///
/// The function uses ASCII, C40, the set for lowercase letters and bytes. The last word can be a return to ASCII, which a
/// code without free words does not need. Thus the result also has the number of words that are `necessary`.
({List<int> all, int necessary}) dataMatrixWordsOf(String text, {required bool isGs1}) {
  final bytes = utf8.encode(text);
  final paths = List.generate(bytes.length + 1, (_) => <_Mode, _Path>{});
  paths[0][_ascii] = _Path(null, words: _startOf(bytes, isGs1: isGs1));
  for (var i = 0; i < bytes.length; i++) {
    _addChanges(paths[i]);
    _addAscii(paths, bytes, i);
    _addValues(paths, bytes[i], i);
    _addBinary(paths, i);
  }
  _addChanges(paths.last);
  return _shortestOf([
    (all: _wordsOf(paths.last[_ascii]!, bytes), returns: 0),
    for (final set in C40Set.values)
      if (paths.last[(set: set, phase: 0)] case final path?)
        (all: [..._wordsOf(path, bytes), DataMatrixWord.unlatch], returns: 1),
  ]);
}

/// Returns the words before the text: the mark for GS1 data, and the mark for UTF-8 if the text is not only ASCII.
List<int> _startOf(Uint8List bytes, {required bool isGs1}) => [
  if (isGs1) DataMatrixWord.fnc1,
  if (bytes.any((byte) => byte >= 128)) ...const [DataMatrixWord.characterSet, kUtf8Set + 1],
];

/// Returns the words with the smallest necessary number. The last `returns` words are not necessary in a full code.
({List<int> all, int necessary}) _shortestOf(List<({List<int> all, int returns})> texts) {
  final sizes = [for (final (:all, :returns) in texts) (all: all, necessary: all.length - returns)];
  return sizes.reduce((best, text) => text.necessary < best.necessary ? text : best);
}

void _addPath(Map<_Mode, _Path> paths, _Mode mode, _Path path) {
  final known = paths[mode];
  if (known == null || path.cost < known.cost) paths[mode] = path;
}

/// Adds the paths that change the mode at one position. A path goes to ASCII first, and then to a set.
void _addChanges(Map<_Mode, _Path> paths) {
  for (final set in C40Set.values) {
    if (paths[(set: set, phase: 0)] case final path?) {
      _addPath(paths, _ascii, _Path(path, words: const [DataMatrixWord.unlatch]));
    }
  }
  final path = paths[_ascii];
  if (path == null) return;
  _addPath(paths, (set: .capitals, phase: 0), _Path(path, words: const [DataMatrixWord.c40]));
  _addPath(paths, (set: .letters, phase: 0), _Path(path, words: const [DataMatrixWord.text]));
}

void _addAscii(List<Map<_Mode, _Path>> paths, Uint8List bytes, int i) {
  final path = paths[i][_ascii];
  if (path == null) return;
  final byte = bytes[i];
  final words = byte < 128 ? [byte + 1] : [DataMatrixWord.upperShift, byte - 127];
  _addPath(paths[i + 1], _ascii, _Path(path, words: words));
  if (i + 1 == bytes.length || !_isDigit(byte) || !_isDigit(bytes[i + 1])) return;
  final value = 10 * (byte - 0x30) + bytes[i + 1] - 0x30;
  _addPath(paths[i + 2], _ascii, _Path(path, words: [DataMatrixWord.digits + value]));
}

bool _isDigit(int byte) => byte >= 0x30 && byte <= 0x39;

void _addValues(List<Map<_Mode, _Path>> paths, int byte, int i) {
  for (final MapEntry(key: (:set, :phase), value: path) in paths[i].entries) {
    if (set == null) continue;
    final values = set.valuesOf(byte);
    _addPath(paths[i + 1], (set: set, phase: (phase + values.length) % 3), _Path(path, values: values));
  }
}

/// Adds the paths that write the next characters as a group of bytes.
void _addBinary(List<Map<_Mode, _Path>> paths, int i) {
  final path = paths[i][_ascii];
  if (path == null) return;
  for (var end = i + 1; end < paths.length; end++) {
    final known = paths[end][_ascii];
    if (known != null && path.cost + _wordCost * _binaryLengthOf(end - i) >= known.cost) continue;
    paths[end][_ascii] = _Path(path, binary: (i, end));
  }
}

List<int> _wordsOf(_Path path, Uint8List bytes) {
  final steps = <_Path>[];
  for (_Path? step = path; step != null; step = step.previous) {
    steps.add(step);
  }
  final (words, values) = (<int>[], <int>[]);
  for (final step in steps.reversed) {
    values.addAll(step.values);
    while (values.length >= 3) {
      final value = 1600 * values[0] + 40 * values[1] + values[2] + 1;
      words.addAll([value >> 8, value & 0xFF]);
      values.removeRange(0, 3);
    }
    words.addAll(step.words);
    if (step.binary case (final start, final end)?) words.addAll(_binaryWords(bytes.sublist(start, end), words.length));
  }
  return words;
}

/// Returns the words of a group of bytes that starts after [position] words.
Iterable<int> _binaryWords(Uint8List bytes, int position) {
  final count = bytes.length;
  final length = count > _maxShortBinary ? [_maxShortBinary + count ~/ 250, count % 250] : [count];
  return [
    DataMatrixWord.binary,
    for (final (i, byte) in length.followedBy(bytes).indexed)
      (byte + pseudoRandomOf(position + i + 2, factor: 149, limit: 255)) & 0xFF,
  ];
}

/// Returns [words] with the words that fill a code with space for [count] words.
List<int> fillWords(List<int> words, int count) {
  final all = words.sublist(0, math.min(words.length, count));
  if (all.length < count) all.add(DataMatrixWord.pad);
  while (all.length < count) {
    final value = DataMatrixWord.pad + pseudoRandomOf(all.length + 1, factor: 149, limit: 253);
    all.add(value > 254 ? value - 254 : value);
  }
  return all;
}
