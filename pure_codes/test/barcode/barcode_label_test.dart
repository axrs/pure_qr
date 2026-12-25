import 'package:pure_codes/pure_codes.dart';
import 'package:pure_codes/src/core/line_font.dart';
import 'package:test/test.dart';

BarcodeSymbol _symbolOf(String text, BarcodeFormat format) => encodeBarcode(text: text, format: format).valueOrNull!;

/// Returns the lines of the label below the bars, with `#` for a dark module.
List<String> _labelOf(Bitmap bitmap, {required int height}) => [
  for (var y = height; y < bitmap.height; y++)
    [for (var x = 0; x < bitmap.width; x++) bitmap.get(x: x, y: y) ? '#' : '.'].join(),
];

void main() {
  test('a barcode has no text if the caller does not ask for it', () {
    final code = _symbolOf('A1', .code128);

    expect(code.toBitmap(height: 10).height, 10);
    expect(code.toSvg(), isNot(contains('stroke')));
  });

  test('the text is in the middle below the bars', () {
    final code = _symbolOf('1', .code128);
    final lines = _labelOf(code.toBitmap(height: 10, showText: true), height: 10);

    expect(lines, hasLength(12));
    expect(lines.first, '.' * 66);
    expect(
      [for (final line in lines.skip(2).take(7)) line.substring(29, 35)],
      [
        '...#..',
        '..##..',
        '...#..',
        '...#..',
        '...#..',
        '...#..',
        '..###.',
      ],
    );
  });

  test('an EAN-13 has long bars, and its first digit at the left', () {
    final code = _symbolOf('4006381333931', .ean13);
    final lines = _labelOf(code.toBitmap(height: 10, showText: true), height: 10);

    expect(lines, hasLength(9));
    // The guards at the start, in the middle and at the end are at 11, 56 and 103.
    for (final start in [11, 57, 103]) {
      expect(lines.first.substring(start, start + 3), '#.#');
      expect(lines[4][start], '#');
      expect(lines[5][start], '.');
    }
    expect('#'.allMatches(lines.first), hasLength(6));
    expect(lines[1].substring(4, 9), contains('#'));
  });

  test('a small quiet zone becomes larger for a digit at the side', () {
    expect(_symbolOf('036000291452', .upcA).toBitmap(quietZone: 0, showText: true).width, 95 + 2 * 8);
    expect(_symbolOf('96385074', .ean8).toBitmap(quietZone: 0, showText: true).width, 67);
  });

  test('a long text has more than one line', () {
    final code = _symbolOf('1' * 160, .code128);

    // Each character has 6 modules, so the code has space for 152 of them.
    expect(code.width, 915);
    expect(code.toBitmap(height: 10, showText: true).height, 10 + 2 + 2 * 10);
  });

  test('label writes a different text', () {
    final code = _symbolOf('4006381333931', .ean13);
    final bitmap = code.toBitmap(height: 10, label: 'Item 5');

    expect(bitmap.height, 22);
    expect('$bitmap', '${code.toBitmap(height: 10, showText: true, label: 'Item 5')}');
    expect(code.toBitmap(height: 10, label: '\n').height, 10);
  });

  test('toSvg draws the text as lines, without a font', () {
    final svg = _symbolOf('1', .code128).toSvg(height: 10, showText: true);

    expect(svg, contains('viewBox="0 0 66 22"'));
    expect(svg, contains('stroke-width="1"'));
    expect(svg, contains('d="M31.5 13.5L32.5 12.5L32.5 18.5M31.5 18.5L33.5 18.5"'));
    expect(svg, isNot(contains('<text')));
  });

  for (final (text, format) in <(String, BarcodeFormat)>[
    ('4006381333931', .ean13),
    ('96385074', .ean8),
    ('036000291452', .upcA),
    ('01234565', .upcE),
    ('PKG-00482913', .code128),
    ('010950600013435210ABC', .gs1128),
  ]) {
    test('the decoder reads a ${format.name} with its text', () {
      final image = _symbolOf(text, format).toImage(height: 30, showText: true);
      final results = BarcodeDecoder.decode(image).valueOrNull ?? const [];

      expect(results.map((code) => (code.format, code.text)), [(format, text)]);
    });
  }

  test('each character of ASCII has a different form', () {
    String formOf(int code) {
      final bitmap = Bitmap(width: kGlyphWidth, height: kGlyphFullHeight);
      drawGlyphs(bitmap, glyphsOf(String.fromCharCode(code), x: 0, y: 0, pitch: 6), scale: 1);
      return '$bitmap'.replaceAll('?', ' ');
    }

    expect({for (var code = 0x20; code < 0x7F; code++) formOf(code)}, hasLength(95));
    expect(formOf(0xE9), formOf('?'.codeUnitAt(0)));
  });
}
