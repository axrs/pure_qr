import 'dart:convert';

import 'package:pure_codes/src/core/text_parts.dart';
import 'package:pure_codes/src/maxicode/maxi_code_sets.dart';

/// The number of digits that 6 words hold.
const _digitGroup = 9;

/// The words for the start of a text: the last [words], and the path before them.
final class _Path {
  _Path(_Path this.previous, this.words) : length = previous.length + words.length;

  const _Path.start(this.words) : previous = null, length = words.length;

  final _Path? previous;
  final List<int> words;
  final int length;
}

/// The shortest path for each of the 5 sets.
typedef _Paths = Map<int, _Path>;

/// Returns the words for [text], with the smallest number of words. The last ones fill the space for [count] words.
///
/// Returns `null` if the space is too small.
List<int>? maxiWordsOf(String text, {required int count}) {
  final isLatin1 = text.codeUnits.every((unit) => unit < 256);
  final bytes = isLatin1 ? text.codeUnits : utf8.encode(text);
  // Without a number of a character set, the bytes are Latin-1.
  final start = _Path.start([
    if (!isLatin1) ...const [27, kUtf8Set],
  ]);
  // A word is one character or more, but 6 words can be 9 digits.
  if (bytes.length > count * 2) return null;
  final ends = _pathsOf(bytes, start).entries.toList()..sort((a, b) => a.value.length.compareTo(b.value.length));
  final MapEntry(key: set, value: path) = ends.first;
  return path.length > count ? null : _filled(path, set, count);
}

/// Returns the shortest path for each set at the end of the [bytes].
_Paths _pathsOf(List<int> bytes, _Path start) {
  final paths = List.generate(bytes.length + 1, (_) => <int, _Path>{});
  paths.first[0] = start;
  for (var i = 0; i < bytes.length; i++) {
    _addLatches(paths[i]);
    for (final MapEntry(key: set, value: path) in paths[i].entries) {
      _addNext(paths, bytes, i, set: set, path: path);
    }
  }
  return paths.last;
}

/// Returns the words of [path] and then words with no meaning.
List<int> _filled(_Path path, int set, int count) {
  final steps = [for (_Path? step = path; step != null; step = step.previous) step.words];
  final words = [for (final step in steps.reversed) ...step];
  // The sets C and D have no word without a meaning.
  if (words.length < count && (set == 2 || set == 3)) words.add(kMaxiValues[set][MaxiControl.latch(0)]!);
  final pad = kMaxiValues[set == 2 || set == 3 ? 0 : set][MaxiControl.pad]!;
  return [...words, ...List.filled(count - words.length, pad)];
}

void _add(_Paths paths, int set, _Path path) {
  final known = paths[set];
  if (known == null || path.length < known.length) paths[set] = path;
}

/// Adds the paths that change the set for all the next characters.
void _addLatches(_Paths paths) {
  for (final MapEntry(key: set, value: path) in paths.entries.toList()) {
    for (var next = 0; next < 5; next++) {
      if (next == set) continue;
      final latch = kMaxiValues[set][MaxiControl.latch(next)];
      final shift = kMaxiValues[set][MaxiControl.shift(next)];
      // For the sets C to E, a shift and then the word for the latch in the new set keep the set.
      final lock = kMaxiValues[next][MaxiControl.latch(next)];
      if (latch != null) {
        _add(paths, next, _Path(path, [latch]));
      } else if (shift != null && lock != null) {
        _add(paths, next, _Path(path, [shift, lock]));
      }
    }
  }
}

/// Adds the paths that continue [path] with the bytes from [i].
void _addNext(List<_Paths> paths, List<int> bytes, int i, {required int set, required _Path path}) {
  final values = kMaxiValues[set];
  if (values[bytes[i]] case final value?) _add(paths[i + 1], set, _Path(path, [value]));
  for (var other = 0; other < 5; other++) {
    final (shift, value) = (values[MaxiControl.shift(other)], kMaxiValues[other][bytes[i]]);
    if (shift != null && value != null) _add(paths[i + 1], set, _Path(path, [shift, value]));
  }
  for (final (count, control) in const [(2, MaxiControl.twoFromA), (3, MaxiControl.threeFromA)]) {
    final shift = values[control];
    if (shift == null || i + count > bytes.length) continue;
    final group = [for (final byte in bytes.skip(i).take(count)) ?kMaxiValues[0][byte]];
    if (group.length == count) _add(paths[i + count], set, _Path(path, [shift, ...group]));
  }
  if (i + _digitGroup > bytes.length) return;
  final digits = bytes.sublist(i, i + _digitGroup);
  if (digits.any((byte) => byte < 0x30 || byte > 0x39)) return;
  final number = int.parse(String.fromCharCodes(digits));
  final words = [for (var bit = 24; bit >= 0; bit -= 6) (number >> bit) & 63];
  _add(paths[i + _digitGroup], set, _Path(path, [values[MaxiControl.number]!, ...words]));
}
