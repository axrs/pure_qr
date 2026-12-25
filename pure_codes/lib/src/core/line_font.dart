import 'dart:math' as math;

import 'package:pure_codes/src/core/bitmap.dart';

/// The width of a character in the units of the font. The lines have a width of one unit.
const kGlyphWidth = 5;

/// The height of a capital or of a digit.
const kGlyphHeight = 7;

/// The height of a letter that goes below the line, for example of a `p`.
const kGlyphFullHeight = 9;

/// The lines of the characters of ASCII, from the space to `~`.
///
/// Each group is a line through some points. A point has two digits: x from 0 to 4 and y from 0 to 8. The line of the
/// text is at y = 6. A line with two equal points is a dot.
const _glyphs = [
  '',
  '2024 2626',
  '1012 3032',
  '1016 3036 0242 0444',
  '413010010213334445361605 2026',
  '0010110100 3545463635 4006',
  '460201102031320405162644',
  '2022',
  '30212536',
  '10212516',
  '2125 0244 0442',
  '2125 0343',
  '252617',
  '0343',
  '2626',
  '4006',
  '103041453616050110',
  '112026 1636',
  '01103041420646',
  '0110304142334445361605 1333',
  '36300444',
  '400002324345361605',
  '3020020516364544331304',
  '004016',
  '103041423344453616050413020110 1333',
  '1626444130100102133342',
  '2222 2525',
  '2222 252617',
  '310335',
  '0242 0444',
  '114315',
  '011030414224 2626',
  '3432221314243444413010010516 1636',
  '0602204246 0444',
  '00304142334445360600 0333',
  '4130100105163645',
  '00204244260600',
  '40000646 0333',
  '400006 0333',
  '41301001051636454323',
  '0006 4046 0343',
  '1030 2026 1636',
  '4045361605',
  '0006 4004 2246',
  '000646',
  '0600224046',
  '06004640',
  '20424426040220',
  '06003041423303',
  '20424426040220 3446',
  '06003041423303 2346',
  '413010010213334445361605',
  '0040 2026',
  '000516364540',
  '002640',
  '0016223640',
  '0046 4006',
  '002240 2226',
  '00400646',
  '30101636',
  '0046',
  '10303616',
  '022042',
  '0747',
  '1021',
  '1232434616051444',
  '00063645433202',
  '421203051646',
  '40461605031242',
  '044443321203051646',
  '40302126 1333',
  '421203051646 42473818',
  '0006 02324346',
  '2020 122226 1636',
  '3030 2232372818',
  '0006 4204 2346',
  '10202536',
  '0602122326 23324346',
  '0602324346',
  '123243453616050312',
  '08023243453606',
  '48421203051646',
  '0206 042242',
  '4212031434453606',
  '20253646 1242',
  '0205164642',
  '022642',
  '0216243642',
  '0246 4206',
  '0226 4218',
  '02420646',
  '30212213242536',
  '2028',
  '10212233242516',
  '04133443',
];

/// The distance from the middle of a line to its edge, with a small addition for the rounding of numbers.
const _halfLine = 0.501;

/// A character, and the position of its top left corner in units.
typedef Glyph = ({String character, int x, int y});

/// Returns the glyphs of one line of [text] with its top left corner at ([x], [y]), and [pitch] units between them.
Iterable<Glyph> glyphsOf(String text, {required int x, required int y, required int pitch}) => [
  for (final (i, code) in text.codeUnits.indexed) (character: String.fromCharCode(code), x: x + i * pitch, y: y),
];

/// Returns the lines of [glyph] as lists of points. A character that is not in the font has a question mark.
List<List<({double x, double y})>> _linesOf(Glyph glyph) {
  final index = glyph.character.codeUnitAt(0) - 0x20;
  final lines = _glyphs[index >= 0 && index < _glyphs.length ? index : 0x1F];
  return [
    for (final line in lines.split(' '))
      [
        for (var i = 0; i + 1 < line.length; i += 2)
          (x: glyph.x + int.parse(line[i]) + 0.5, y: glyph.y + int.parse(line[i + 1]) + 0.5),
      ],
  ];
}

/// Returns the lines of [glyphs] as the data of an SVG path. Draw it with a stroke with the width 1.
String svgPathOf(Iterable<Glyph> glyphs) => [
  for (final glyph in glyphs)
    for (final line in _linesOf(glyph))
      for (final (i, (:x, :y)) in line.indexed) '${i == 0 ? 'M' : 'L'}$x $y',
].join();

/// Draws [glyphs] into [bitmap], with [scale] pixels for each unit.
void drawGlyphs(Bitmap bitmap, Iterable<Glyph> glyphs, {required int scale}) {
  for (final glyph in glyphs) {
    final lines = _linesOf(glyph);
    bitmap.rectFn(
      c: (x: glyph.x * scale, y: glyph.y * scale),
      size: (width: kGlyphWidth * scale, height: kGlyphFullHeight * scale),
      fn: (p, value) {
        final point = (x: glyph.x + (p.x + 0.5) / scale, y: glyph.y + (p.y + 0.5) / scale);
        return (value ?? false) || lines.any((line) => _isOnLine(line, point));
      },
    );
  }
}

bool _isOnLine(List<({double x, double y})> line, ({double x, double y}) point) {
  for (var i = 1; i < line.length; i++) {
    final (start, end) = (line[i - 1], line[i]);
    final (dx, dy) = (end.x - start.x, end.y - start.y);
    final (px, py) = (point.x - start.x, point.y - start.y);
    final length = dx * dx + dy * dy;
    // The nearest point of the line can also be one of its ends.
    final part = length == 0 ? 0.0 : ((px * dx + py * dy) / length).clamp(0.0, 1.0);
    final (x, y) = (px - part * dx, py - part * dy);
    if (math.sqrt(x * x + y * y) <= _halfLine) return true;
  }
  return false;
}
