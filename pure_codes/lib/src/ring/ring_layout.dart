import 'dart:typed_data';

import 'package:pure_codes/src/core/error_correction.dart';
import 'package:pure_codes/src/ring/ring_random.dart';

/// The number of modules on a side of the smallest code, with its two rings.
const kMinRingSize = 22;

/// The number of modules on a side of the largest code, with its two rings.
const kMaxRingSize = 182;

/// The difference between a size and the next size.
const kRingSizeStep = 2;

/// The number of modules of the header on one side of the code.
const kHeaderSideLength = 16;

/// The number of modules of the header on the four sides.
const kHeaderLength = 4 * kHeaderSideLength;

/// The number of parity levels. A code uses the highest level that has sufficient space for its text.
const kParityLevels = 16;

/// The largest number of words in a block of Reed-Solomon over GF(2^8).
const _maxBlockWords = 255;

/// The width of the dark ring and the light ring together.
const _ringWidth = 2;

/// The start of the sequence for the scrambler. The size of the code changes it.
const _scramblerSeed = 0x436F6465;

/// The words of a block of Reed-Solomon: `length` words, of which `parity` words are for the correction.
typedef RingBlock = ({int length, int parity});

/// Returns the part of the words that are parity words in [level], as a percentage.
int parityPercentOf(int level) => 10 + 4 * level;

/// Returns the lowest parity level that a code with [ecc] can have. The parts are almost the same as in a QR code.
int minParityLevelOf(ErrorCorrection ecc) => switch (ecc) {
  .low => 3,
  .medium => 7,
  .quartile => 11,
  .high => 14,
};

/// The position of each part of a code of one size.
final class RingLayout {
  RingLayout._({required this.size, required this.data, required this.mask});

  /// Returns the layout for [size]. Make sure that [size] is a size of a code.
  factory RingLayout.of(int size) => _cache[size] ??= _create(size);

  static final Map<int, RingLayout> _cache = {};

  /// The number of modules on a side, with the two rings.
  final int size;

  /// The index `y * size + x` of each module of the words. The 8 modules of a word are together.
  final Int32List data;

  /// The scrambler: 1 for each module of [data] that changes its color.
  final Uint8List mask;

  /// The number of words in the code.
  int get wordCount => data.length >> 3;

  /// Returns the blocks of a code with [parityLevel]. The word `i` of the code belongs to the block `i % blocks.length`.
  List<RingBlock> blocksOf(int parityLevel) {
    final count = (wordCount + _maxBlockWords - 1) ~/ _maxBlockWords;
    final parity = (wordCount * parityPercentOf(parityLevel) + 100 * count - 1) ~/ (100 * count);
    return [
      for (var i = 0; i < count; i++) (length: (wordCount + count - 1 - i) ~/ count, parity: parity),
    ];
  }

  /// Returns the number of words for the text in a code with [parityLevel].
  int capacityOf(int parityLevel) => blocksOf(parityLevel).fold(0, (sum, block) => sum + block.length - block.parity);

  static RingLayout _create(int size) {
    final data = _dataOf(size, headerModulesOf(size).toSet());
    return ._(size: size, data: data, mask: _maskOf(size, data.length));
  }
}

final Map<int, Int32List> _headerModules = {};

/// Returns the index `y * size + x` of each module of the header. They start at the top, and go clockwise.
///
/// The decoder needs these modules for all the sizes, and the full layout only for one size.
Int32List headerModulesOf(int size) => _headerModules[size] ??= _createHeaderModules(size);

Int32List _createHeaderModules(int size) {
  final start = (size - kHeaderSideLength) ~/ 2;
  const near = _ringWidth;
  final far = size - 1 - _ringWidth;
  return .fromList([
    for (var i = start; i < start + kHeaderSideLength; i++) near * size + i,
    for (var i = start; i < start + kHeaderSideLength; i++) i * size + far,
    for (var i = start; i < start + kHeaderSideLength; i++) far * size + size - 1 - i,
    for (var i = start; i < start + kHeaderSideLength; i++) (size - 1 - i) * size + near,
  ]);
}

/// Returns the modules of the words, in bands of two rows. Each second band goes from right to left.
Int32List _dataOf(int size, Set<int> header) {
  final modules = [
    for (var y = _ringWidth; y < size - _ringWidth; y += 2)
      for (var i = _ringWidth; i < size - _ringWidth; i++)
        for (final row in [y, y + 1]) row * size + ((y - _ringWidth) % 4 == 0 ? i : size - 1 - i),
  ].where((module) => !header.contains(module)).toList();
  return .fromList(modules);
}

Uint8List _maskOf(int size, int length) {
  final mask = Uint8List(length);
  var random = _scramblerSeed ^ size;
  for (var i = 0; i < length; i++) {
    random = nextRandom(random);
    mask[i] = (random >> 16) & 1;
  }
  return mask;
}
