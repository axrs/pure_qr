import 'dart:math' as math;

import 'package:pure_codes/pure_codes.dart';
import 'package:pure_codes/src/barcode/data_bar_rows.dart';
import 'package:pure_codes/src/barcode/data_bar_stack.dart';
import 'package:test/test.dart';

import '../../benchmark/scene.dart';
import 'stacked_examples.dart';

BarcodeSymbol _symbolOf(String text, BarcodeFormat format) => encodeBarcode(text: text, format: format).valueOrNull!;

List<(BarcodeFormat, String)> _read(CodeImage image, {Set<BarcodeFormat>? formats}) => [
  for (final result in BarcodeDecoder.decode(image, formats: formats).valueOrNull ?? const <BarcodeResult>[])
    (result.format, result.text),
];

void main() {
  group('the rows are those of the example, and decode reads', () {
    for (final (format, text, isSmall, rows) in kStackedExamples) {
      final height = isSmall ? 13 : 69;
      test('${format.name} $text${isSmall ? ' in the small form' : ''}', () {
        final code = _symbolOf(text, format);
        final modules = [
          for (final row in stackRowsOf(format, code.widths, height: height)!)
            row.modules.map((isDark) => isDark ? '1' : '0').join(),
        ];
        expect(modules, rows);
        final readHeight = isSmall ? 29 : 40 * (rows.length + 3) ~/ 4;
        expect(_read(code.toImage(height: readHeight)), [(format, code.text)]);
      });
    }
  });

  test('decode reads the longest text, in 5 rows or more', () {
    final code = _symbolOf('91ABCDEFGHIJKLMNOPQRSTUVWXYZABCDEFG', .dataBarExpandedStacked);
    for (final height in [175, 200, 250]) {
      expect(_read(code.toImage(height: height)), [(code.format, code.text)]);
    }
  });

  for (final (format, text) in const [
    (BarcodeFormat.dataBarStacked, '20012345678909'),
    (BarcodeFormat.dataBarExpandedStacked, '01900123456789083103001750'),
  ]) {
    test('decode reads a photo of a ${format.name} at any angle', () {
      final label = labelOf(_symbolOf(text, format));
      for (final turn in [90.0, 180.0, 215.0]) {
        final random = math.Random(5);
        final photo = Scene(side: 3.0 * label.width, turn: turn, tilt: 20, noise: 5).photograph(label, random);
        expect(_read(photo), [(format, text)], reason: '$turn');
      }
    });
  }

  test('decode does not give a stacked code that the caller did not ask for', () {
    final image = _symbolOf('20012345678909', .dataBarStacked).toImage(height: 69);
    expect(_read(image, formats: {.dataBar, .dataBarExpanded, .dataBarExpandedStacked}), isEmpty);
  });

  test('two rows of different codes do not become one code', () {
    // The check of the code includes the finder patterns and the characters of the two rows.
    expect(stackedDigitsOf('0,1,100,200', '1,2,300,400'), isNull);
    expect(stackedDigitsOf('1,1,100,200', '0,2,300,400'), isNull);
  });

  test('the text below the rows makes the image higher', () {
    final code = _symbolOf('20012345678909', .dataBarStacked);
    expect(code.toBitmap(height: 69, showText: true).height, greaterThan(code.toBitmap(height: 69).height));
    expect(code.toSvg(height: 69, showText: true), contains('<path'));
    expect(_read(code.toImage(height: 69, showText: true)), [(code.format, code.text)]);
  });
}
