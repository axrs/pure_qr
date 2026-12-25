import 'dart:typed_data';

import 'package:pure_codes/src/core/word_field.dart';

/// The largest number of layers of a compact code.
const kMaxCompactLayers = 4;

/// The largest number of layers of a full code.
const kMaxFullLayers = 32;

/// The distance between two lines of the reference grid of a full code, in modules.
const kReferenceSpacing = 16;

/// The field of the words of the mode message.
final WordField kModeField = WordField(4, polynomial: 0x13);

final Map<int, WordField> _fields = {
  6: WordField(6, polynomial: 0x43),
  8: WordField(8, polynomial: 0x12D),
  10: WordField(10, polynomial: 0x409),
  12: WordField(12, polynomial: 0x1069),
};

/// The position of each part of an Aztec code of one size.
///
/// The positions are `y * size + x`.
final class AztecLayout {
  /// Creates the layout for a code with a number of [layers] of data around its center.
  AztecLayout({required this.isCompact, required this.layers});

  /// `true` for a small code. It has a smaller center, and no reference grid.
  final bool isCompact;

  /// The number of layers of data. Each layer has a width of 2 modules.
  final int layers;

  /// The side without the reference grid, in modules.
  int get _baseSize => (isCompact ? 11 : 14) + 4 * layers;

  /// The number of modules on a side.
  int get size => isCompact ? _baseSize : _baseSize + 1 + 2 * ((_baseSize ~/ 2 - 1) ~/ (kReferenceSpacing - 1));

  /// The distance from the center to the line of the mode message.
  int get modeDistance => isCompact ? 5 : 7;

  /// The number of bits of a word.
  int get wordBits => switch (layers) {
    <= 2 => 6,
    <= 8 => 8,
    <= 22 => 10,
    _ => 12,
  };

  /// The field of the words.
  WordField get field => _fields[wordBits]!;

  /// The number of modules for the words. Some modules at the start can be free.
  int get bitCount => ((isCompact ? 88 : 112) + 16 * layers) * layers;

  /// The number of words, with the words for the error correction.
  int get wordCount => bitCount ~/ wordBits;

  /// The number of bits of the mode message: the bits for the layers, for the words of data, and for the correction.
  ({int layers, int words, int parity}) get modeBits =>
      isCompact ? (layers: 2, words: 6, parity: 20) : (layers: 5, words: 11, parity: 24);

  /// Returns the position of each line of the data, without the lines of the reference grid.
  List<int> get _lines {
    if (isCompact) return [for (var i = 0; i < _baseSize; i++) i];
    final (half, center) = (_baseSize ~/ 2, size ~/ 2);
    int distanceOf(int i) => i + i ~/ (kReferenceSpacing - 1) + 1;
    return [
      for (var i = half - 1; i >= 0; i--) center - distanceOf(i),
      for (var i = 0; i < half; i++) center + distanceOf(i),
    ];
  }

  /// The positions of the bits of the words, from the outer layer to the inner layer.
  late final Int32List data = _dataPositions();

  Int32List _dataPositions() {
    final (lines, last) = (_lines, _baseSize - 1);
    int at(int x, int y) => lines[y] * size + lines[x];
    final positions = Int32List(bitCount);
    var start = 0;
    for (var layer = 0; layer < layers; layer++) {
      final length = (layers - layer) * 4 + (isCompact ? 9 : 12);
      final first = 2 * layer;
      for (var i = 0; i < 2 * length; i++) {
        final (along, across) = (first + i ~/ 2, first + i % 2);
        positions[start + i] = at(across, along);
        positions[start + 2 * length + i] = at(along, last - across);
        positions[start + 4 * length + i] = at(last - across, last - along);
        positions[start + 6 * length + i] = at(last - along, across);
      }
      start += 8 * length;
    }
    return positions;
  }

  /// The positions of the bits of the mode message, clockwise from the top left.
  late final List<int> mode = () {
    final (center, distance) = (size ~/ 2, modeDistance);
    int at(int x, int y) => (center + y) * size + center + x;
    // The middle of each side of a full code is a part of the reference grid.
    final steps = isCompact ? const [-3, -2, -1, 0, 1, 2, 3] : const [-5, -4, -3, -2, -1, 1, 2, 3, 4, 5];
    return [
      for (final step in steps) at(step, -distance),
      for (final step in steps) at(distance, step),
      for (final step in steps) at(-step, distance),
      for (final step in steps) at(-distance, -step),
    ];
  }();

  /// Returns the color of the module at ([x], [y]) from the center, with `true` for dark.
  ///
  /// Returns `null` for a module of the data or of the mode message.
  bool? patternAt(int x, int y) {
    final distance = x.abs() > y.abs() ? x.abs() : y.abs();
    if (distance < modeDistance) return distance.isEven;
    if (distance == modeDistance && x.abs() + y.abs() >= 2 * distance - 1) return _isOrientationMark(x, y);
    if (isCompact || (x % kReferenceSpacing != 0 && y % kReferenceSpacing != 0)) return null;
    return (x + y).isEven;
  }

  /// The three modules at each corner show the orientation: 3, 2, 1 and 0 dark modules, clockwise from the top left.
  bool _isOrientationMark(int x, int y) {
    if (x < 0 && y < 0) return true;
    if (x > 0 && y < 0) return x == modeDistance;
    return x == modeDistance && y == modeDistance - 1;
  }
}
