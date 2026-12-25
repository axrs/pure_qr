import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_codes/src/aztec/aztec_mode.dart';

/// The largest number of bytes in a group, and in a group whose length has 5 bits.
const _maxBinary = 2078;
const _maxShortBinary = 31;

/// A value, and its number of bits.
typedef _Code = ({int value, int width});

/// The codes that start a text in UTF-8: a shift to the punctuation marks, the function FLG(2), and the digits 26.
const _utf8Start = <_Code>[
  (value: 0, width: 5),
  (value: 0, width: 5),
  (value: 2, width: 3),
  (value: 4, width: 4),
  (value: 8, width: 4),
];

/// The codes for the start of a text. Each path has the codes that it adds to the path [previous].
final class _Path {
  _Path(this.previous, this.codes, {this.bytes = (0, 0)})
    : bits = (previous?.bits ?? 0) + codes.fold<int>(0, (sum, code) => sum + code.width) + 8 * (bytes.$2 - bytes.$1);

  final _Path? previous;
  final List<_Code> codes;

  /// The start and the end of the bytes that follow the [codes].
  final (int, int) bytes;

  /// The number of bits of the full path.
  final int bits;
}

/// Returns the bits for [text], with the smallest possible number of bits. Each value of the result is 0 or 1.
List<int> aztecBitsOf(String text) {
  final isAscii = text.codeUnits.every((unit) => unit < 128);
  final bytes = utf8.encode(text);
  final paths = List.generate(bytes.length + 1, (_) => <AztecMode, _Path>{});
  paths[0][.upper] = _Path(null, isAscii ? const [] : _utf8Start);
  for (var i = 0; i < bytes.length; i++) {
    _addLatches(paths[i]);
    _addTexts(paths, bytes, i);
    _addBinary(paths, i);
  }
  final best = paths.last.values.reduce((a, b) => a.bits <= b.bits ? a : b);
  return _bitsOf(best, bytes);
}

void _addPath(Map<AztecMode, _Path> paths, AztecMode mode, _Path path) {
  final known = paths[mode];
  if (known == null || path.bits < known.bits) paths[mode] = path;
}

/// Adds the paths that change the mode at one position. Each mode needs 3 changes or less.
void _addLatches(Map<AztecMode, _Path> paths) {
  for (var round = 0; round < 3; round++) {
    for (final MapEntry(key: mode, value: path) in paths.entries.toList()) {
      for (final MapEntry(key: code, value: change) in mode.changes.entries) {
        if (!change.isShift) _addPath(paths, change.mode, _Path(path, [(value: code, width: mode.width)]));
      }
    }
  }
}

/// Adds the paths that write the next one or two characters with a code of a mode, or after a shift.
void _addTexts(List<Map<AztecMode, _Path>> paths, Uint8List bytes, int i) {
  for (final count in [1, if (i + 1 < bytes.length) 2]) {
    final text = String.fromCharCodes(bytes, i, i + count);
    for (final MapEntry(key: mode, value: path) in paths[i].entries) {
      if (_codeOf(mode, text) case final code?) _addPath(paths[i + count], mode, _Path(path, [code]));
      for (final MapEntry(key: shift, value: change) in mode.changes.entries) {
        if (!change.isShift) continue;
        if (_codeOf(change.mode, text) case final code?) {
          _addPath(paths[i + count], mode, _Path(path, [(value: shift, width: mode.width), code]));
        }
      }
    }
  }
}

_Code? _codeOf(AztecMode mode, String text) {
  final value = mode.texts.indexOf(text);
  return value < 0 ? null : (value: value, width: mode.width);
}

/// Adds the paths that write the next characters as a group of bytes.
void _addBinary(List<Map<AztecMode, _Path>> paths, int i) {
  for (final MapEntry(key: mode, value: path) in paths[i].entries) {
    if (!mode.hasBinary) continue;
    for (var count = 1; count <= math.min(_maxBinary, paths.length - 1 - i); count++) {
      final isShort = count <= _maxShortBinary;
      final known = paths[i + count][mode];
      if (known != null && path.bits + (isShort ? 10 : 21) + 8 * count >= known.bits) continue;
      final codes = [
        (value: kAztecBinary, width: 5),
        (value: isShort ? count : 0, width: 5),
        if (!isShort) (value: count - _maxShortBinary, width: 11),
      ];
      paths[i + count][mode] = _Path(path, codes, bytes: (i, i + count));
    }
  }
}

List<int> _bitsOf(_Path path, Uint8List bytes) {
  final steps = <_Path>[];
  for (_Path? step = path; step != null; step = step.previous) {
    steps.add(step);
  }
  return [
    for (final step in steps.reversed) ...[
      for (final code in step.codes) ..._split(code),
      for (final byte in bytes.sublist(step.bytes.$1, step.bytes.$2)) ..._split((value: byte, width: 8)),
    ],
  ];
}

Iterable<int> _split(_Code code) => [for (var i = code.width - 1; i >= 0; i--) (code.value >> i) & 1];
