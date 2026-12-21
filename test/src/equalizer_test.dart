import 'dart:typed_data';

import 'package:pure_qr/pure_qr.dart';
import 'package:pure_qr/src/equalizer.dart';
import 'package:test/test.dart';

import 'test_utils.dart';

const _size = 25;

/// Returns the brightness of each module of [code], which has a border of one module.
///
/// The [share] is the part of the light of a module that goes to the modules on its left and right.
Float64List _brightnessOf(Bitmap code, {double share = 0, double dark = 20, double light = 220}) {
  double at(int x, int y) => code.isInside(x: x, y: y) && code.get(x: x, y: y) ? dark : light;
  return .fromList([
    for (var y = 0; y < code.height; y++)
      for (var x = 0; x < code.width; x++) (1 - 2 * share) * at(x, y) + share * (at(x - 1, y) + at(x + 1, y)),
  ]);
}

void main() {
  final code = encodeCode(text: 'EQUALIZER', opts: const QrOpts(version: 2, border: 1));
  final modules = encodeCode(text: 'EQUALIZER', opts: const QrOpts(version: 2, border: 0));

  test('reads modules that are sharp', () {
    expect('${equalize(_brightnessOf(code), size: _size)}', '$modules');
  });

  test('reads modules that have 44% of their light from the neighbors', () {
    expect('${equalize(_brightnessOf(code, share: 0.22), size: _size)}', '$modules');
  });

  test('reads a light code on a dark background', () {
    expect('${equalize(_brightnessOf(code, share: 0.2, dark: 220, light: 20), size: _size)}', '$modules');
  });

  test('reads a code with more light on one side', () {
    final brightness = _brightnessOf(code, dark: 20, light: 60);
    for (var i = 0; i < brightness.length; i++) {
      brightness[i] += 6 * (i % code.width);
    }

    expect('${equalize(brightness, size: _size)}', '$modules');
  });

  test('modules with the same brightness keep only the fixed patterns', () {
    final result = equalize(Float64List((_size + 2) * (_size + 2)), size: _size);

    expect(result.get(x: 0, y: 0), isTrue);
    expect(result.get(x: 1, y: 1), isFalse);
  });
}
