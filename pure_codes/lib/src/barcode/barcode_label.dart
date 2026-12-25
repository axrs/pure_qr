import 'dart:math' as math;

import 'package:pure_codes/src/barcode/barcode_format.dart';
import 'package:pure_codes/src/core/line_font.dart';

/// The distance between two characters, in modules.
const _pitch = 6;

/// The distance between two lines of text, in modules.
const _linePitch = 10;

/// The width of a digit in the bars of an EAN or UPC code. The number below it has the same width.
const _digitWidth = 7;

/// The number of modules that the long bars of an EAN or UPC code go below the other bars.
const _longBar = 5;

/// The text below the bars of a code.
///
/// The position x = 0 is the start of the first bar, and y = 0 is the end of the bars. The `height` is the number of
/// modules that the text needs, and the `quietZone` is the smallest one that has space for the text.
typedef BarcodeLabel = ({
  List<Glyph> glyphs,
  int height,
  int quietZone,
  int longBar,
  bool Function(int x) isLongBar,
});

/// The position of the numbers of an EAN or UPC code: the first digit of each group, and the start of the group.
typedef _Groups = List<({int digit, int count, int x})>;

/// The groups of a code. The bars before `start`, after `end` and at the `middle` are long.
typedef _Layout = ({_Groups groups, int start, int end, int? middle});

/// The digits at the left and at the right of the bars are this far from them.
const _before = -_digitWidth - 1;

/// The space for a digit at the left or at the right of the bars.
const _outside = _digitWidth + 1;

const _Layout _ean13 = (
  groups: [(digit: 0, count: 1, x: _before), (digit: 1, count: 6, x: 3), (digit: 7, count: 6, x: 50)],
  start: 3,
  end: 92,
  middle: 47,
);

const _Layout _ean8 = (
  groups: [(digit: 0, count: 4, x: 3), (digit: 4, count: 4, x: 36)],
  start: 3,
  end: 64,
  middle: 33,
);

const _Layout _upcA = (
  groups: [
    (digit: 0, count: 1, x: _before),
    (digit: 1, count: 5, x: 10),
    (digit: 6, count: 5, x: 50),
    (digit: 11, count: 1, x: 96),
  ],
  start: 10,
  end: 85,
  middle: 47,
);

const _Layout _upcE = (
  groups: [(digit: 0, count: 1, x: _before), (digit: 1, count: 6, x: 3), (digit: 7, count: 1, x: 52)],
  start: 3,
  end: 45,
  middle: null,
);

/// Returns the label with the digits of an EAN or UPC code below their bars, or `null` for the other formats.
BarcodeLabel? digitLabelOf(String digits, BarcodeFormat format) {
  final layout = switch (format) {
    .ean13 => _ean13,
    .ean8 => _ean8,
    .upcA => _upcA,
    .upcE => _upcE,
    .code128 || .gs1128 => null,
  };
  if (layout == null) return null;
  final (:groups, :start, :end, :middle) = layout;
  return (
    glyphs: [
      for (final (:digit, :count, :x) in groups)
        ...glyphsOf(digits.substring(digit, digit + count), x: x + 1, y: 1, pitch: _digitWidth),
    ],
    height: kGlyphHeight + 2,
    quietZone: groups.first.x < 0 ? _outside : 0,
    longBar: _longBar,
    isLongBar: (x) => x < start || x >= end || (middle != null && (x - middle).abs() <= 2),
  );
}

/// Returns the label with [text] in the middle below a code with [width] modules.
///
/// A text that is too long for one line has more lines. A control character is a space.
BarcodeLabel centeredLabelOf(String text, {required int width}) {
  final characters = text.replaceAll(RegExp(r'[\x00-\x1F\x7F]'), ' ').trim();
  final count = math.max(1, (width + 1) ~/ _pitch);
  final lines = [
    for (var i = 0; i < characters.length; i += count) characters.substring(i, math.min(characters.length, i + count)),
  ];
  return (
    glyphs: [
      for (final (i, line) in lines.indexed)
        ...glyphsOf(line, x: (width - _pitch * line.length + 1) ~/ 2, y: 2 + i * _linePitch, pitch: _pitch),
    ],
    height: lines.isEmpty ? 0 : 2 + lines.length * _linePitch,
    quietZone: 0,
    longBar: 0,
    isLongBar: (_) => false,
  );
}
