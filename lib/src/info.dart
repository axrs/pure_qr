import 'dart:typed_data';

/// Error correction level.
///
/// Higher levels can recover from more damage at the cost of data capacity.
enum ErrorCorrection {
  /// Level L: recovers approximately 7% of codewords.
  low,

  /// Level M: recovers approximately 15% of codewords.
  medium,

  /// Level Q: recovers approximately 25% of codewords.
  quartile,

  /// Level H: recovers approximately 30% of codewords.
  high,
}

/// QR payload encoding mode.
enum EncodingType {
  /// Digits 0-9 only ([QrInfo.numericAlphabet]).
  numeric,

  /// Digits, uppercase letters, and a few symbols
  /// ([QrInfo.alphanumericAlphabet]).
  alphanumeric,

  /// Arbitrary 8-bit data (UTF-8 by default).
  byte,

  /// Shift JIS kanji characters (not supported for encoding).
  kanji,

  /// Extended Channel Interpretation (not supported for encoding).
  eci,
}

/// Metadata and helper methods for QR code generation.
/// Reference: ISO/IEC 18004:2024
class QrInfo {
  const QrInfo._();

  /// ISO/IEC 18004:2024 Table 1: QR symbol codeword capacity by version (data plus error correction).
  static const List<int> bytes = [
    // 1,  2,  3,   4,   5,   6,   7,   8,   9,  10,  11,  12,  13,  14,  15,  16,  17,  18,  19,   20,
    26, 44, 70, 100, 134, 172, 196, 242, 292, 346, 404, 466, 532, 581, 655, 733, 815, 901, 991, 1085,
    //  21,   22,   23,   24,   25,   26,   27,   28,   29,   30,   31,   32,   33,   34,   35,   36,   37,   38,   39,   40
    1156,
    1258,
    1364,
    1474,
    1588,
    1706,
    1828,
    1921,
    2051,
    2185,
    2323,
    2465,
    2611,
    2761,
    2876,
    3034,
    3196,
    3362,
    3532,
    3706,
  ];

  /// ISO/IEC 18004:2024 Table 9: error correction codewords per block by version and level.
  static const Map<ErrorCorrection, List<int>> wordsPerBlock = {
    ErrorCorrection.low: [
      7,
      10,
      15,
      20,
      26,
      18,
      20,
      24,
      30,
      18,
      20,
      24,
      26,
      30,
      22,
      24,
      28,
      30,
      28,
      28,
      28,
      28,
      30,
      30,
      26,
      28,
      30,
      30,
      30,
      30,
      30,
      30,
      30,
      30,
      30,
      30,
      30,
      30,
      30,
      30,
    ],
    ErrorCorrection.medium: [
      10,
      16,
      26,
      18,
      24,
      16,
      18,
      22,
      22,
      26,
      30,
      22,
      22,
      24,
      24,
      28,
      28,
      26,
      26,
      26,
      26,
      28,
      28,
      28,
      28,
      28,
      28,
      28,
      28,
      28,
      28,
      28,
      28,
      28,
      28,
      28,
      28,
      28,
      28,
      28,
    ],
    ErrorCorrection.quartile: [
      13,
      22,
      18,
      26,
      18,
      24,
      18,
      22,
      20,
      24,
      28,
      26,
      24,
      20,
      30,
      24,
      28,
      28,
      26,
      30,
      28,
      30,
      30,
      30,
      30,
      28,
      30,
      30,
      30,
      30,
      30,
      30,
      30,
      30,
      30,
      30,
      30,
      30,
      30,
      30,
    ],
    ErrorCorrection.high: [
      17,
      28,
      22,
      16,
      22,
      28,
      26,
      26,
      24,
      28,
      24,
      28,
      22,
      24,
      24,
      30,
      28,
      28,
      26,
      28,
      30,
      24,
      30,
      30,
      30,
      30,
      30,
      30,
      30,
      30,
      30,
      30,
      30,
      30,
      30,
      30,
      30,
      30,
      30,
      30,
    ],
  };

  /// ISO/IEC 18004:2024 Table 9: error correction block count by version and level.
  static const Map<ErrorCorrection, List<int>> eccBlocks = {
    ErrorCorrection.low: [
      1,
      1,
      1,
      1,
      1,
      2,
      2,
      2,
      2,
      4,
      4,
      4,
      4,
      4,
      6,
      6,
      6,
      6,
      7,
      8,
      8,
      9,
      9,
      10,
      12,
      12,
      12,
      13,
      14,
      15,
      16,
      17,
      18,
      19,
      19,
      20,
      21,
      22,
      24,
      25,
    ],
    ErrorCorrection.medium: [
      1,
      1,
      1,
      2,
      2,
      4,
      4,
      4,
      5,
      5,
      5,
      8,
      9,
      9,
      10,
      10,
      11,
      13,
      14,
      16,
      17,
      17,
      18,
      20,
      21,
      23,
      25,
      26,
      28,
      29,
      31,
      33,
      35,
      37,
      38,
      40,
      43,
      45,
      47,
      49,
    ],
    ErrorCorrection.quartile: [
      1,
      1,
      2,
      2,
      4,
      4,
      6,
      6,
      8,
      8,
      8,
      10,
      12,
      16,
      12,
      17,
      16,
      18,
      21,
      20,
      23,
      23,
      25,
      27,
      29,
      34,
      34,
      35,
      38,
      40,
      43,
      45,
      48,
      51,
      53,
      56,
      59,
      62,
      65,
      68,
    ],
    ErrorCorrection.high: [
      1,
      1,
      2,
      4,
      4,
      4,
      5,
      6,
      8,
      8,
      11,
      11,
      16,
      16,
      18,
      16,
      19,
      21,
      25,
      25,
      25,
      34,
      30,
      32,
      35,
      37,
      40,
      42,
      45,
      48,
      51,
      54,
      57,
      60,
      63,
      66,
      70,
      74,
      77,
      81,
    ],
  };

  /// Validates QR version is within range [1..40].
  static void validateVersion(int version) {
    if (version < 1 || version > 40) {
      throw ArgumentError('Invalid QR version: $version. Must be between 1 and 40.');
    }
  }

  /// Encodes version into symbol size (modules per side).
  static int size({required int version}) {
    validateVersion(version);
    return 21 + 4 * (version - 1);
  }

  /// Decodes symbol size into version.
  static double decodeSize({required int size}) => (size - 17) / 4;

  /// ISO/IEC 18004:2024 Table 3: map version ranges 1-9, 10-26, and 27-40 to count-width indexes.
  static int sizeType({required int version}) => (version + 7) ~/ 17;

  /// ISO/IEC 18004:2024 Annex E Table E.1: row/column coordinate list of alignment-pattern centres.
  static List<int> alignmentPatterns({required int version}) {
    validateVersion(version);
    if (version == 1) return [];
    const first = 6;
    final last = size(version: version) - first - 1;
    final distance = last - first;
    final count = (distance / 28.0).ceil();
    var interval = distance ~/ count;
    if (interval % 2 != 0) {
      interval += 1;
    } else if ((distance % count) * 2 >= count) {
      interval += 2;
    }
    final res = [first];
    for (var m = 1; m < count; m++) {
      res.add(last - (count - m) * interval);
    }
    res.add(last);
    return res;
  }

  /// ISO/IEC 18004:2024 §7.9.1 Table 12: error-correction-level indicators for the top two format-information data bits.
  static const Map<ErrorCorrection, int> ecCode = {
    ErrorCorrection.low: 0x01, // 0b01
    ErrorCorrection.medium: 0x00, // 0b00
    ErrorCorrection.quartile: 0x03, // 0b11
    ErrorCorrection.high: 0x02, // 0b10
  };

  /// ISO/IEC 18004:2024 §7.9.1 final paragraph: XOR the 15-bit format information with mask pattern 101010000010010.
  static const int formatMask = 0x5412; // 0b101010000010010

  /// ISO/IEC 18004:2024 §7.9.1 / Annex C.2: append the 10-bit BCH remainder for the 5 data bits, then apply the fixed QR format mask.
  static int formatBits({required ErrorCorrection ecc, required int maskIdx}) {
    final data = (ecCode[ecc]! << 3) | maskIdx;
    var d = data;
    for (var i = 0; i < 10; i++) {
      d = (d << 1) ^ (((d >> 9) & 1) * 0x537); // 0b10100110111 = 0x537
    }
    return (((data << 10) | d) ^ formatMask) & 0x7FFF;
  }

  /// ISO/IEC 18004:2024 §7.10 / Annex D.2: append the 12-bit Golay remainder to the 6-bit version word; version information is not masked.
  static int versionBits({required int version}) {
    var d = version;
    for (var i = 0; i < 12; i++) {
      d = (d << 1) ^ (((d >> 11) & 1) * 0x1F25); // 0b1111100100101 = 0x1F25
    }
    return (version << 12) | d;
  }

  /// ISO/IEC 18004:2024 Table 3 gives QR character-count widths for data modes.
  static int lengthBits({required int version, required EncodingType type}) {
    const table = {
      EncodingType.numeric: [10, 12, 14],
      EncodingType.alphanumeric: [9, 11, 13],
      EncodingType.byte: [8, 16, 16],
      EncodingType.kanji: [8, 10, 12],
      EncodingType.eci: [0, 0, 0],
    };
    return table[type]![sizeType(version: version)];
  }

  /// ISO/IEC 18004:2024 §7.4.2 Table 2: 4-bit QR mode indicators.
  static const Map<EncodingType, String> modeBits = {
    EncodingType.numeric: '0001',
    EncodingType.alphanumeric: '0010',
    EncodingType.byte: '0100',
    EncodingType.kanji: '1000',
    EncodingType.eci: '0111',
  };

  /// ISO/IEC 18004:2024 Table 1 / §7.5.1 Table 9: derive total data bits and short/long RS block layout.
  static ({
    int words,
    int numBlocks,
    int shortBlocks,
    int blockLen,
    int capacity,
    int total,
  })
  capacity({required int version, required ErrorCorrection ecc}) {
    final totalBytes = bytes[version - 1];
    final words = wordsPerBlock[ecc]![version - 1];
    final numBlocks = eccBlocks[ecc]![version - 1];
    final blockLen = (totalBytes ~/ numBlocks) - words;
    final shortBlocks = numBlocks - (totalBytes % numBlocks);
    return (
      words: words,
      numBlocks: numBlocks,
      shortBlocks: shortBlocks,
      blockLen: blockLen,
      capacity: (totalBytes - words * numBlocks) * 8,
      total: (words + blockLen) * numBlocks + numBlocks - shortBlocks,
    );
  }

  /// Characters allowed in [EncodingType.numeric] mode.
  static const String numericAlphabet = '0123456789';

  /// Characters allowed in [EncodingType.alphanumeric] mode
  /// (ISO/IEC 18004:2024 Table 5).
  static const String alphanumericAlphabet = r'0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ $%*+-./:';

  static const int _noIndex = 0xFF;
  static final Uint8List _alphanumericIndexes = _indexesOf(alphanumericAlphabet);

  /// Returns the index in [alphabet] of each ASCII code, or [_noIndex].
  static Uint8List _indexesOf(String alphabet) {
    final indexes = Uint8List(128)..fillRange(0, 128, _noIndex);
    for (var i = 0; i < alphabet.length; i++) {
      indexes[alphabet.codeUnitAt(i)] = i;
    }
    return indexes;
  }

  /// Maps each character of [input] to its index in [alphabet], which has only ASCII characters.
  ///
  /// Throws an [ArgumentError] if [input] contains a character that is not
  /// in [alphabet].
  static List<int> decodeAlphabet({required String alphabet, required String input}) {
    final indexes = _indexesOf(alphabet);
    final res = Uint8List(input.length);
    for (var i = 0; i < input.length; i++) {
      final unit = input.codeUnitAt(i);
      final index = unit < indexes.length ? indexes[unit] : _noIndex;
      if (index == _noIndex) {
        throw ArgumentError('Unknown letter: "${input[i]}". Allowed: $alphabet');
      }
      res[i] = index;
    }
    return res;
  }

  /// Returns [value] as a binary string left-padded with zeros to [len] bits.
  static String bin(int value, int len) {
    return value.toRadixString(2).padLeft(len, '0');
  }

  /// Detects the smallest [EncodingType] able to represent [str]:
  /// numeric, then alphanumeric, then byte.
  static EncodingType detectType(String str) {
    var type = EncodingType.numeric;
    for (var i = 0; i < str.length; i++) {
      final unit = str.codeUnitAt(i);
      final index = unit < 128 ? _alphanumericIndexes[unit] : _noIndex;
      if (index == _noIndex) return .byte;
      // The digits are the first 10 characters of the alphabet.
      if (index >= 10) type = .alphanumeric;
    }
    return type;
  }

  /// Returns the number of set bits in the lower 32 bits of [n].
  static int popcnt(int n) {
    var c = 0;
    var v = n & 0xFFFFFFFF;
    for (; v != 0; v &= v - 1) {
      c++;
    }
    return c;
  }

  /// Returns the [EncodingType] matching the 4-bit mode indicator [bits]
  /// (see [modeBits]), or `null` if no mode matches.
  static EncodingType? modeFromBits(String bits) {
    for (final entry in modeBits.entries) {
      if (entry.value == bits) return entry.key;
    }
    return null;
  }
}
