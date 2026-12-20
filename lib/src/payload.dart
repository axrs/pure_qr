import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_qr/src/debug.dart';
import 'package:pure_qr/src/info.dart';

const _modeBits = 4;

/// The mode indicator after the last segment.
const _terminator = 0;

/// Returns the text of the corrected [data] of a code.
///
/// Throws an [Exception] if the data is too short, has a value that is not valid, or has a kanji segment.
String decodePayload(Uint8List data, {required int version}) {
  qrLog(() => 'decodePayload: version=$version, dataLen=${data.length}');
  final text = StringBuffer();
  final end = data.length * 8;
  var position = 0;
  while (position + _modeBits <= end) {
    final mode = _readMode(data, at: position, isFirst: text.isEmpty);
    position += _modeBits;
    if (mode == null) break;
    if (mode == .eci) {
      position += _eciLength(data, at: position);
      continue;
    }
    final countBits = QrInfo.lengthBits(version: version, type: mode);
    if (position + countBits > end) break;
    final count = _readBits(data, at: position, length: countBits);
    final segment = _Segment(mode: mode, start: position + countBits, count: count);
    text.write(segment.readText(data));
    position = segment.end;
  }
  return text.toString();
}

/// Returns the mode of the indicator at the bit [at], or `null` for the terminator and for an indicator that is not known.
///
/// Throws an [Exception] if the first indicator is not known. The data is then not the data of a code.
EncodingType? _readMode(Uint8List data, {required int at, required bool isFirst}) {
  final indicator = _readBits(data, at: at, length: _modeBits);
  final mode = QrInfo.modeFromBits(QrInfo.bin(indicator, _modeBits));
  if (mode == null && isFirst && indicator != _terminator) throw Exception('Unknown mode: $indicator');
  return mode;
}

/// Returns the number of bits of the ECI designator. The decoder does not use its value.
int _eciLength(Uint8List data, {required int at}) {
  final first = _readBits(data, at: at, length: 8);
  final length = switch (first) {
    < 0x80 => 8,
    < 0xC0 => 16,
    _ => 24,
  };
  _checkEnd(data, at + length);
  return length;
}

/// A part of the data with one encoding mode.
final class _Segment {
  const _Segment({required this.mode, required this.start, required this.count});

  final EncodingType mode;

  /// The first bit after the number of characters.
  final int start;

  /// The number of characters, or of bytes.
  final int count;

  /// The number of bits for a group of 0, 1, 2 or more characters. The last element is for a full group.
  List<int> get _groupLengths => switch (mode) {
    .numeric => const [0, 4, 7, 10],
    .alphanumeric => const [0, 6, 11],
    .byte => const [0, 8],
    .kanji => throw Exception('Kanji mode not supported'),
    .eci => const [0],
  };

  /// The position after the last bit.
  int get end {
    final lengths = _groupLengths;
    final size = lengths.length - 1;
    return start + count ~/ size * lengths.last + lengths[count % size];
  }

  String readText(Uint8List data) {
    _checkEnd(data, end);
    final groups = _readGroups(data);
    return switch (mode) {
      .numeric => groups.map((group) => '${group.value}'.padLeft(group.size, '0')).join(),
      .alphanumeric => groups.map(_toLetters).join(),
      .byte || .kanji || .eci => _toText([for (final group in groups) group.value]),
    };
  }

  Iterable<({int value, int size})> _readGroups(Uint8List data) sync* {
    final lengths = _groupLengths;
    var position = start;
    for (var left = count; left > 0; left -= lengths.length - 1) {
      final size = math.min(left, lengths.length - 1);
      yield (value: _readBits(data, at: position, length: lengths[size]), size: size);
      position += lengths[size];
    }
  }
}

String _toLetters(({int value, int size}) group) {
  const alphabet = QrInfo.alphanumericAlphabet;
  final (:value, :size) = group;
  final indexes = [if (size == 2) value ~/ alphabet.length, if (size == 2) value % alphabet.length else value];
  if (indexes.first >= alphabet.length) throw Exception('Invalid alphanumeric value: $value');
  return indexes.map((index) => alphabet[index]).join();
}

/// Returns the text of [bytes] as UTF-8, or as Latin-1 if it is not valid UTF-8.
String _toText(List<int> bytes) {
  try {
    return utf8.decode(bytes);
  } on FormatException catch (_) {
    return .fromCharCodes(bytes);
  }
}

int _readBits(Uint8List data, {required int at, required int length}) {
  _checkEnd(data, at + length);
  var value = 0;
  for (var bit = at; bit < at + length; bit++) {
    value = (value << 1) | ((data[bit >> 3] >> (7 - (bit & 7))) & 1);
  }
  return value;
}

void _checkEnd(Uint8List data, int end) {
  if (end > data.length * 8) throw Exception('Not enough bits');
}
