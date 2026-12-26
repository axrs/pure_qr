import 'dart:math' as math;

import 'package:pure_codes/pure_codes.dart';
import 'package:test/test.dart';

import '../../benchmark/scene.dart';

BarcodeSymbol? _symbolOf(String text, BarcodeFormat format) => encodeBarcode(text: text, format: format).valueOrNull;

/// Returns the elements of the code: `W` for a wide one and `n` for a thin one.
String? _elements(String text, BarcodeFormat format) =>
    _symbolOf(text, format)?.widths.map((width) => width > 1 ? 'W' : 'n').join();

List<(BarcodeFormat, String)> _read(CodeImage image, {Set<BarcodeFormat>? formats}) => [
  for (final result in BarcodeDecoder.decode(image, formats: formats).valueOrNull ?? const <BarcodeResult>[])
    (result.format, result.text),
];

void main() {
  // The bars of these codes agree with those of the package `barcode`, which is a different generator.
  group('the bars are correct for', () {
    test('a Code 39', () {
      const star = 'nWnnWnWnn';
      expect(_elements('9', .code39), '$star n nnWWnnWnn n $star'.replaceAll(' ', ''));
    });

    test('a Codabar', () {
      expect(_elements('A0B', .codabar), 'nnWWnWn n nnnnnWW n nWnWnnW'.replaceAll(' ', ''));
    });

    test('an Interleaved 2 of 5', () {
      expect(_elements('01', .itf), 'nnnn nWnnWnWnnW Wnn'.replaceAll(' ', ''));
    });

    test('a Code 93', () {
      // The start, A, the check characters A and U, the end, and the last bar.
      expect(_symbolOf('A', .code93)?.widths, [
        ...const [1, 1, 1, 1, 4, 1],
        ...const [2, 1, 1, 1, 1, 3],
        ...const [2, 1, 1, 1, 1, 3],
        ...const [2, 2, 1, 1, 2, 1],
        ...const [1, 1, 1, 1, 4, 1],
        1,
      ]);
    });
  });

  test('the encoder adds what a format needs', () {
    expect(_symbolOf('1540014128876', .itf14)?.text, '15400141288763');
    expect(_symbolOf('123', .itf)?.text, '0123');
    expect(_symbolOf('40156', .codabar)?.text, 'A40156A');
    expect(_symbolOf('C40156D', .codabar)?.text, 'C40156D');
  });

  for (final (text, format, reason) in <(String, BarcodeFormat, String)>[
    ('part', .code39, 'a small letter'),
    ('A*B', .code39, 'the character of the start'),
    ('', .code39, 'no text'),
    ('café', .code93, 'a character that is not in ASCII'),
    ('', .code93, 'no text'),
    ('15400141288764', .itf14, 'a wrong check digit'),
    ('12a4', .itf, 'a letter'),
    ('A12', .codabar, 'a letter at only one end'),
    ('1A2', .codabar, 'a letter in the middle'),
  ]) {
    test('${format.name} fails for $reason', () => expect(_symbolOf(text, format), isNull));
  }

  for (final (text, format) in <(String, BarcodeFormat)>[
    (r'PART 47-11.$/+%', .code39),
    ('X', .code39),
    ('Part 4711 {b}~', .code93),
    ('\x00\x01\x1B !,/:;@[`{\x7F', .code93),
    ('15400141288763', .itf14),
    ('0123456789', .itf),
    (r'B12-$:/.+C', .codabar),
  ]) {
    test('the decoder reads a ${format.name} with ${text.length} characters', () {
      final image = _symbolOf(text, format)!.toImage(showText: true);

      expect(_read(image), [(format, text)]);
      expect(
        _read(image, formats: BarcodeFormat.values.toSet()..remove(format)),
        format == .itf14 ? isNotEmpty : isEmpty,
      );
    });

    test('the decoder reads a photo of a ${format.name} with ${text.length} characters', () {
      final symbol = _symbolOf(text, format)!;
      final side = 3.0 * (symbol.width + 20);
      for (final turn in [15.0, 195.0]) {
        final scene = Scene(side: side, turn: turn, tilt: 35, noise: 8, blur: 1);
        expect(_read(scene.photograph(labelOf(symbol), math.Random(1))), [(format, text)], reason: '$turn');
      }
    });
  }

  test('the decoder reads each character of ASCII in a Code 93', () {
    final all = String.fromCharCodes([for (var i = 0; i < 128; i++) i]);

    expect(_read(_symbolOf(all, .code93)!.toImage(scale: 2, height: 20)), [(BarcodeFormat.code93, all)]);
  });

  test('the decoder reads bars with a ratio of 2 to 1', () {
    for (final (text, format) in <(String, BarcodeFormat)>[('AB-1', .code39), ('123456', .itf), ('A123D', .codabar)]) {
      final widths = [for (final width in _symbolOf(text, format)!.widths) width > 1 ? 2 : 1];
      final code = BarcodeSymbol(format: format, text: text, widths: widths);

      expect(_read(code.toImage(scale: 3)), [(format, text)]);
    }
  });

  test('the decoder gives an ITF-14 as an Interleaved 2 of 5, if the caller asks only for this format', () {
    final image = _symbolOf('15400141288763', .itf14)!.toImage();

    expect(_read(image, formats: {.itf}), [(BarcodeFormat.itf, '15400141288763')]);
    expect(_read(_symbolOf('15400141288764', .itf)!.toImage(), formats: {.itf14}), isEmpty);
  });

  test('the decoder does not read a code that is too short, or that has an error', () {
    expect(_read(_symbolOf('1234', .itf)!.toImage()), isEmpty);
    expect(_read(_symbolOf('12', .codabar)!.toImage()), isEmpty);
    final widths = [..._symbolOf('PART', .code93)!.widths];
    // Change the first character from P to a different one.
    widths.setRange(6, 12, const [1, 3, 1, 1, 1, 2]);
    expect(_read(BarcodeSymbol(format: .code93, text: '', widths: widths).toImage()), isEmpty);
  });
}
