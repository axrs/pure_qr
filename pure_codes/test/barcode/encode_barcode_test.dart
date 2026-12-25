import 'package:pure_codes/pure_codes.dart';
import 'package:test/test.dart';

/// Returns the modules of the code: `1` for a dark module and `0` for a light module.
String _modules(String text, BarcodeFormat format) {
  final widths = encodeBarcode(text: text, format: format).valueOrNull?.widths ?? const [];
  return [for (final (i, width) in widths.indexed) (i.isEven ? '1' : '0') * width].join();
}

void main() {
  // The bars of these codes agree with those of the package `barcode`, which is a different generator.
  test('EAN-13 has the correct bars', () {
    expect(
      _modules('4006381333931', .ean13),
      '101'
      '0001101'
      '0100111'
      '0101111'
      '0111101'
      '0001001'
      '0110011' //
      '01010'
      '1000010'
      '1000010'
      '1000010'
      '1110100'
      '1000010'
      '1100110'
      '101',
    );
  });

  test('EAN-8 has the correct bars', () {
    expect(
      _modules('96385074', .ean8),
      '101'
      '0001011'
      '0101111'
      '0111101'
      '0110111'
      '01010'
      '1001110'
      '1110010'
      '1000100'
      '1011100'
      '101',
    );
  });

  test('UPC-E has the correct bars for the two start digits', () {
    expect(
      _modules('01234565', .upcE),
      '101'
      '0110011'
      '0010011'
      '0111101'
      '0011101'
      '0111001'
      '0101111'
      '010101',
    );
    expect(_modules('1113449', .upcE), hasLength(51));
  });

  test('UPC-A has the bars of an EAN-13 that starts with 0', () {
    expect(_modules('036000291452', .upcA), _modules('0036000291452', .ean13));
  });

  test('Code 128 has the correct symbols', () {
    // Start B, H, i, the check symbol 84 and the stop symbol.
    expect(
      encodeBarcode(text: 'Hi', format: .code128).valueOrNull?.widths,
      [2, 1, 1, 2, 1, 4, 2, 3, 1, 1, 1, 3, 1, 4, 2, 1, 1, 2, ..._checkOfHi, 2, 3, 3, 1, 1, 1, 2],
    );
  });

  // A code has 35 modules, and 11 for each symbol between the start symbol and the check symbol.
  for (final (text, symbols, reason) in [
    ('12345678', 4, 'pairs of digits'),
    ('A', 1, 'one character'),
    ('ab\tcd', 6, 'one character of the other set'),
    ('ABC123456', 7, 'a change of the set'),
    ('1234567', 5, 'a digit with no pair'),
  ]) {
    test('Code 128 needs $symbols symbols for $reason', () {
      expect(encodeBarcode(text: text, format: .code128).valueOrNull?.width, 35 + 11 * symbols);
    });
  }

  test('the function adds a check digit', () {
    String? textOf(String text, BarcodeFormat format) => encodeBarcode(text: text, format: format).valueOrNull?.text;

    expect(textOf('400638133393', .ean13), '4006381333931');
    expect(textOf('9638507', .ean8), '96385074');
    expect(textOf('03600029145', .upcA), '036000291452');
    expect(textOf('0123456', .upcE), '01234565');
  });

  for (final (text, format, reason) in <(String, BarcodeFormat, String)>[
    ('4006381333932', .ean13, 'a wrong check digit'),
    ('40063813339', .ean13, 'too few digits'),
    ('40063813339311', .ean13, 'too many digits'),
    ('40063813339a', .ean13, 'a letter'),
    ('2123456', .upcE, 'a start digit that is not 0 or 1'),
    ('', .code128, 'no text'),
    ('', .gs1128, 'no text'),
    ('café', .code128, 'a character that is not in ASCII'),
  ]) {
    test('${format.name} fails for $reason', () {
      expect(
        encodeBarcode(text: text, format: format),
        isA<CodeFailure<BarcodeSymbol>>().having((f) => f.reason, 'reason', CodeFailureReason.unsupportedText),
      );
    });
  }

  group('BarcodeSymbol', () {
    const symbol = BarcodeSymbol(format: .ean8, text: '', widths: [1, 2, 3]);

    test('toBitmap gives the bars with the quiet zone', () {
      expect('${symbol.toBitmap(height: 2, quietZone: 1)}', ' X  XXX \n X  XXX ');
      expect(symbol.toBitmap().width, 6 + 2 * 7);
      expect(symbol.toBitmap(height: -1, quietZone: -1, scale: 3).height, 3);
    });

    test('toImage gives dark pixels for the bars', () {
      expect(symbol.toImage(height: 1, quietZone: 0, scale: 1).data, [0, 255, 255, 0, 0, 0]);
    });

    test('toSvg gives one shape for each bar', () {
      expect(symbol.toSvg(height: 5, quietZone: 1), contains('<path d="M1 0h1v5h-1zM4 0h3v5h-3z"/>'));
    });
  });
}

const _checkOfHi = [1, 2, 4, 1, 1, 2];
