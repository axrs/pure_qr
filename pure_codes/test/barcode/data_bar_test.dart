import 'package:pure_codes/pure_codes.dart';
import 'package:pure_codes/src/barcode/data_bar_table.dart';
import 'package:test/test.dart';

/// The modules of the examples of the standard ISO/IEC 24724 and of the GS1 General Specifications.
///
/// The text has no check digit. The first space of a code is not in the symbol.
const _omni = {
  '0950110153001': '010000010100000101000111110000010111101101011100100011011101000101100000000111001110110111001101',
  '2001234567890': '010100011101000001001111111000010100110110111110110000010010100101100000000111000110110110001101',
  '0441234567890': '010010001000010001000111000000010101000001100110101100100100000101111110000011000010100011100101',
  '0001234567890': '010101001000000001001111111000010111001011011110111001010110000101111111000111001100111101110101',
};

const _expanded = {
  '01906141410000153202000150':
      '01011000110011000010111111110000101001000100001111011100111000101000101111000000111001110101111110110101'
      '00000100000110001111110000101000000100011010010',
  '0198898765432106320201234515991231':
      '01001000011000110110111111110000101110000110010100011010000001100010101111110000111010011100000010010100'
      '111110111001100011111100001011101100000100100100011110010110001011111111001110001101111010000101',
  '01900123456789083103001750':
      '01011100100000100110111111110000101110000100110001010111101110011000101111000000111001011100011101110111'
      '10101111000110001111110000101011000010011111010',
  '1012A': '010100000110100000101111111100001010001000000010110101111100100111001011110000000010011101111111010101',
  '25595011015340010123456789':
      '01000110001100010110111111110000101000000101011000011000011001110010101111100000011001000011101000010010'
      '00011011111010001111110000101001011111100111011001000111100100101111111100111011111001100100110010011100'
      '010111100011110000001010',
};

BarcodeSymbol? _symbolOf(String text, BarcodeFormat format) => encodeBarcode(text: text, format: format).valueOrNull;

String _modulesOf(BarcodeSymbol code) => [
  for (final (i, width) in code.widths.indexed) (i.isEven ? '1' : '0') * width,
].join();

String? _read(BarcodeSymbol code) => BarcodeDecoder.decode(
  code.toImage(scale: 2, height: 32),
  formats: {code.format},
).valueOrNull?.single.text;

void main() {
  test('the tables have the number of characters of the standard', () {
    expect((kDataBarOutside.length, kDataBarInside.length, kExpandedCharacters.length), (2841, 1597, 4192));
  });

  group('the modules are those of the example', () {
    for (final (format, examples) in [(BarcodeFormat.dataBar, _omni), (BarcodeFormat.dataBarExpanded, _expanded)]) {
      for (final MapEntry(key: text, value: modules) in examples.entries) {
        test('${format.name} $text', () {
          final code = _symbolOf(text, format)!;
          // The spaces at the two ends are a part of the light area.
          expect(_modulesOf(code), modules.replaceAll(RegExp(r'^0|0$'), ''));
          expect(_read(code), code.text);
        });
      }
    }
  });

  group('each short form and each mode gives the text back:', () {
    for (final (name, text) in [
      ('a product', '0100012345678905'),
      ('a product and a batch', '010001234567890510ABC123'),
      ('kilograms, short', '01900123456789083103032767'),
      ('kilograms, long', '01900123456789083103032768'),
      ('pounds, 2 decimals', '01900123456789083202009999'),
      ('pounds, 3 decimals', '01900123456789083203022767'),
      ('a weight and a date', '0190012345678908310501234517991231'),
      ('a price', '01900123456789083922795'),
      ('a price and a currency', '0190012345678908393270912345'),
      ('a separator', '10ABC\u001D21xyz'),
      ('small letters and marks', '99aB!"%&\'()*+,-./:;<=>?_ z'),
      ('capitals after small letters', '99abcABCDEFGHIJ012345678'),
      ('the longest text', '0100012345678905${'1' * 58}'),
      ('one digit', '7'),
    ]) {
      test(name, () => expect(_read(_symbolOf(text, .dataBarExpanded)!), text));
    }
  });

  test('a text with an odd number of digits stays the same', () {
    for (var length = 1; length < 40; length++) {
      final text = '1234567890' * 4;
      expect(_read(_symbolOf(text.substring(0, length), .dataBarExpanded)!), text.substring(0, length));
    }
  });

  test('the encoder adds and examines the check digit', () {
    expect(_symbolOf('2001234567890', .dataBar)?.text, '20012345678909');
    expect(_symbolOf('20012345678901', .dataBar), isNull);
  });

  test('a text that the format cannot hold gives a failure', () {
    expect(_symbolOf('', .dataBarExpanded), isNull);
    expect(_symbolOf('10é', .dataBarExpanded), isNull);
    expect(_symbolOf('10#', .dataBarExpanded), isNull);
    expect(_symbolOf('1' * 100, .dataBarExpanded), isNull);
    expect(_symbolOf('abc', .dataBar), isNull);
  });
}
