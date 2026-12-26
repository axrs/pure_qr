import 'package:pure_codes/pure_codes.dart' as codes;
import 'package:pure_qr_site/src/plain.dart';
import 'package:test/test.dart';

void main() {
  for (final kind in PlainKind.values) {
    test('the sample of ${kind.label} makes a code that the decoder reads', () {
      final (:code, :problem) = makePlain(kind, kind.sample);
      expect(problem, isNull);
      expect(code!.svg, startsWith('<svg'));
      expect(code.isReadable, isTrue);
      final image = code.toImage(1024);
      expect(image.width, inInclusiveRange(512, 1024));
      expect(code.toPng(1024)!.sublist(1, 4), 'PNG'.codeUnits);
    });

    test('an empty text makes no code of ${kind.label}, and tells why', () {
      expect(makePlain(kind, ' '), (code: null, problem: 'Type a text to make a code.'));
    });
  }

  test('each kind has a name for a person', () {
    for (final kind in PlainKind.values) {
      expect(kind.label, matches(RegExp('^[A-Zr]')));
      expect(kind.label, isNot(kind.name));
    }
  });

  test('the page makes each kind of code of pure_codes', () {
    expect(
      {for (final kind in PlainKind.values) ?kind.format},
      {
        ...codes.CodeFormat.all,
        // The set of all the kinds has no Pharmacode, because a scan must ask for it.
        codes.CodeFormat.pharmacode,
      },
    );
  });

  test('a barcode has its text below the bars, unless the person switches it off', () {
    final withText = makePlain(PlainKind.code128, 'ABC').code!;
    final without = makePlain(PlainKind.code128, 'ABC', showText: false).code!;
    expect(withText.toImage(400).height, greaterThan(without.toImage(400).height));
    expect(withText.svg.length, greaterThan(without.svg.length));
  });

  test('a text that the kind cannot hold gives a problem with the text that it needs', () {
    expect(makePlain(PlainKind.ean13, 'hello').problem, contains('12 or 13 digits'));
    expect(makePlain(PlainKind.aruco4x4, '-1').problem, contains('from 0 to'));
    expect(makePlain(PlainKind.microQr, 'a' * 100).problem, contains('very short'));
  });
}
