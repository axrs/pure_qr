/// Encodes and decodes with assertions off. `no_asserts_test.dart` runs this program in its own process.
library;

// This file is a program that a test runs. It is not a test.
// ignore_for_file: prefer-correct-test-file-name

import 'dart:io';
import 'dart:typed_data';

import 'package:pure_qr/pure_qr.dart';

/// The data code words and the error correction code words of "HELLO WORLD", version 1, level M.
const _data = [32, 91, 11, 120, 209, 114, 220, 77, 67, 64, 236, 17, 236, 17, 236, 17];
const _errorCorrection = [196, 35, 39, 119, 235, 215, 231, 226, 93, 23];

void main() {
  stdout.writeln('asserts: ${_assertsAreOn()}');
  stdout.writeln('encode: ${_encodesKnownWords()}');
  stdout.writeln('correct: ${_correctsErrors()}');
}

bool _assertsAreOn() {
  try {
    assert(false, 'This always fails if assertions are on.');
    return false;
  } on AssertionError {
    return true;
  }
}

bool _encodesKnownWords() {
  final words = const Rs(eccWords: 10).encode(Uint8List.fromList(_data));
  return words.join(',') == _errorCorrection.join(',');
}

bool _correctsErrors() {
  final block = Uint8List.fromList([..._data, ..._errorCorrection]);
  final damaged = Uint8List.fromList(block)
    ..[0] ^= 0xFF
    ..[9] ^= 0x5A;
  return const Rs(eccWords: 10).decode(damaged).join(',') == block.join(',');
}
