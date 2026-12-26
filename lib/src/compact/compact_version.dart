import 'package:pure_qr/src/info.dart';

/// The kinds of compact code.
enum CompactQrFormat {
  /// Micro QR, from the standard ISO/IEC 18004: a small square with one finder pattern.
  micro,

  /// rMQR, from the standard ISO/IEC 23941: a rectangle that is long and low.
  rectangular,
}

/// The number of blocks of a code, and the number of words for the error correction in each block.
typedef CompactBlocks = ({int correctionWords, int count});

/// The modes that the package can encode, in the order of the lists of [CompactVersion].
const _modes = [EncodingType.numeric, EncodingType.alphanumeric, EncodingType.byte];

/// The numbers of a size of a compact code.
final class CompactVersion {
  const CompactVersion._({
    required this.format,
    required this.name,
    required this.width,
    required this.height,
    required this.words,
    required this.modeBits,
    required this.terminatorBits,
    required this.countBits,
    required this.levels,
  });

  /// The kind of code.
  final CompactQrFormat format;

  /// The name in the standard, for example `M3` or `R11x43`.
  final String name;

  /// The number of modules in a row.
  final int width;

  /// The number of rows.
  final int height;

  /// The number of words, with those for the error correction.
  final int words;

  /// The number of bits of a mode indicator.
  final int modeBits;

  /// The number of light bits after the data, if there is space for them.
  final int terminatorBits;

  /// The number of bits for the number of characters: with digits, with capitals, and with bytes.
  final List<int> countBits;

  /// The blocks for each error correction level. The level `null` can only find errors, and cannot repair them.
  final Map<ErrorCorrection?, CompactBlocks> levels;

  /// Returns `true` if the last word of the data has only 4 bits.
  bool get hasHalfWord => name == 'M1' || name == 'M3';

  /// Returns the number of words of the data.
  int dataWordsOf(ErrorCorrection? ecc) => switch (levels[ecc]) {
    (:final correctionWords, :final count) => words - correctionWords * count,
    null => 0,
  };

  /// Returns the number of bits of the data.
  int dataBitsOf(ErrorCorrection? ecc) => 8 * dataWordsOf(ecc) - (hasHalfWord ? 4 : 0);

  /// Returns the number of bits for the number of characters, or `null` if the size does not have the mode [type].
  int? countBitsOf(EncodingType type) => countBits.elementAtOrNull(_modes.indexOf(type) & 0xFF);

  /// Returns the value of the mode indicator for [type].
  int modeOf(EncodingType type) => _modes.indexOf(type) + (format == .micro ? 0 : 1);

  /// Returns the mode for the value of a mode indicator, or `null` if the package cannot read this mode.
  EncodingType? typeOf(int mode) => switch (mode - (format == .micro ? 0 : 1)) {
    final index when index >= 0 && index < countBits.length => _modes[index],
    6 when format == .rectangular => .eci,
    _ => null,
  };
}

/// The sizes of a Micro QR code: M1 to M4.
const List<CompactVersion> kMicroVersions = [
  ._(
    format: .micro,
    name: 'M1',
    width: 11,
    height: 11,
    words: 5,
    modeBits: 0,
    terminatorBits: 3,
    countBits: [3],
    levels: {null: (correctionWords: 2, count: 1)},
  ),
  ._(
    format: .micro,
    name: 'M2',
    width: 13,
    height: 13,
    words: 10,
    modeBits: 1,
    terminatorBits: 5,
    countBits: [4, 3],
    levels: {.low: (correctionWords: 5, count: 1), .medium: (correctionWords: 6, count: 1)},
  ),
  ._(
    format: .micro,
    name: 'M3',
    width: 15,
    height: 15,
    words: 17,
    modeBits: 2,
    terminatorBits: 7,
    countBits: [5, 4, 4],
    levels: {.low: (correctionWords: 6, count: 1), .medium: (correctionWords: 8, count: 1)},
  ),
  ._(
    format: .micro,
    name: 'M4',
    width: 17,
    height: 17,
    words: 24,
    modeBits: 3,
    terminatorBits: 9,
    countBits: [6, 5, 5],
    levels: {
      .low: (correctionWords: 8, count: 1),
      .medium: (correctionWords: 10, count: 1),
      .quartile: (correctionWords: 14, count: 1),
    },
  ),
];

/// The height, the width, the number of words, and [CompactVersion.countBits].
///
/// Then the blocks for the medium and for the high error correction. The first number is the words for the error correction
/// in each block, and the second number is the number of blocks.
const _sizes = [
  (7, 43, 13, [4, 3, 3], (7, 1), (10, 1)), //
  (7, 59, 21, [5, 5, 4], (9, 1), (14, 1)), //
  (7, 77, 32, [6, 5, 5], (12, 1), (22, 1)), //
  (7, 99, 44, [7, 6, 5], (16, 1), (30, 1)), //
  (7, 139, 68, [7, 6, 6], (24, 1), (22, 2)), //
  (9, 43, 21, [5, 5, 4], (9, 1), (14, 1)), //
  (9, 59, 33, [6, 5, 5], (12, 1), (22, 1)), //
  (9, 77, 49, [7, 6, 5], (18, 1), (16, 2)), //
  (9, 99, 66, [7, 6, 6], (24, 1), (22, 2)), //
  (9, 139, 99, [8, 7, 6], (18, 2), (22, 3)), //
  (11, 27, 15, [4, 4, 3], (8, 1), (10, 1)), //
  (11, 43, 31, [6, 5, 5], (12, 1), (20, 1)), //
  (11, 59, 47, [7, 6, 5], (16, 1), (16, 2)), //
  (11, 77, 67, [7, 6, 6], (24, 1), (22, 2)), //
  (11, 99, 89, [8, 7, 6], (16, 2), (30, 2)), //
  (11, 139, 132, [8, 7, 7], (24, 2), (30, 3)), //
  (13, 27, 21, [5, 5, 4], (9, 1), (14, 1)), //
  (13, 43, 41, [6, 6, 5], (14, 1), (28, 1)), //
  (13, 59, 60, [7, 6, 6], (22, 1), (20, 2)), //
  (13, 77, 85, [7, 7, 6], (16, 2), (28, 2)), //
  (13, 99, 113, [8, 7, 7], (20, 2), (26, 3)), //
  (13, 139, 166, [8, 8, 7], (20, 3), (28, 4)), //
  (15, 43, 51, [7, 6, 6], (18, 1), (18, 2)), //
  (15, 59, 74, [7, 7, 6], (26, 1), (24, 2)), //
  (15, 77, 103, [8, 7, 7], (18, 2), (24, 3)), //
  (15, 99, 136, [8, 7, 7], (24, 2), (22, 4)), //
  (15, 139, 199, [9, 8, 7], (24, 3), (26, 5)), //
  (17, 43, 61, [7, 6, 6], (22, 1), (20, 2)), //
  (17, 59, 88, [8, 7, 6], (16, 2), (30, 2)), //
  (17, 77, 122, [8, 7, 7], (22, 2), (28, 3)), //
  (17, 99, 160, [8, 8, 7], (20, 3), (26, 4)), //
  (17, 139, 232, [9, 8, 8], (20, 4), (26, 6)), //
];

/// The sizes of an rMQR code, in the order of the standard.
final List<CompactVersion> kRectangularVersions = [
  for (final (height, width, words, countBits, medium, high) in _sizes)
    ._(
      format: .rectangular,
      name: 'R${height}x$width',
      width: width,
      height: height,
      words: words,
      modeBits: 3,
      terminatorBits: 3,
      countBits: countBits,
      levels: {
        .medium: (correctionWords: medium.$1, count: medium.$2),
        .high: (correctionWords: high.$1, count: high.$2),
      },
    ),
];
