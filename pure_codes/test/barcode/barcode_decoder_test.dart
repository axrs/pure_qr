import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_codes/pure_codes.dart';
import 'package:test/test.dart';

import '../../benchmark/scene.dart';
import '../ring/ring_test_utils.dart' show mapPixels, sheetOf;

const _product = '4006381333931';

BarcodeSymbol _symbolOf(String text, BarcodeFormat format) => switch (encodeBarcode(text: text, format: format)) {
  CodeSuccess(:final value) => value,
  CodeFailure(:final reason) => throw StateError('No code: $reason'),
};

List<BarcodeResult> _read(CodeImage image, {Set<BarcodeFormat>? formats, bool stopAtFirst = false}) =>
    BarcodeDecoder.decode(image, formats: formats, stopAtFirst: stopAtFirst).valueOrNull ?? const [];

List<String> _textsIn(Scene scene, {String text = _product, BarcodeFormat format = .ean13}) => [
  for (final result in _read(scene.photograph(labelOf(_symbolOf(text, format)), math.Random(1)))) result.text,
];

void main() {
  for (final (text, format) in <(String, BarcodeFormat)>[
    ('Hello, World! 42', .code128),
    ('q', .code128),
    ('\u0000\u001F\t tab, then 1234567 and ~\u007F', .code128),
    ('0109506000134352\u{1D}21AB12', .gs1128),
    (_product, .ean13),
    ('96385074', .ean8),
    ('036000291452', .upcA),
    ('01234565', .upcE),
    ('11134497', .upcE),
  ]) {
    test('decode reads ${format.name} with ${text.length} characters', () {
      final result = _read(_symbolOf(text, format).toImage()).single;

      expect((result.format, result.text), (format, text));
    });
  }

  test('decode reads each pair of digits and each first digit of an EAN-13', () {
    for (var i = 0; i < 100; i++) {
      final symbol = _symbolOf('${i % 10}${'$i'.padLeft(2, '0') * 5}${i ~/ 10}', .ean13);

      expect(_read(symbol.toImage(scale: 2, height: 30), formats: {.ean13}).single.text, symbol.text);
    }
  });

  group('decode reads a photo with', () {
    for (final (name, scene) in [
      ('a turn of 10 degrees', const Scene(side: 350, turn: 10)),
      ('a turn of 127 degrees', const Scene(side: 350, turn: 127)),
      ('a code that is upside down', const Scene(side: 350, turn: 180)),
      ('a tilt of 55 degrees', const Scene(side: 350, tilt: 55, turn: 30)),
      ('paper on a cylinder', const Scene(side: 350, curve: 60, tilt: 20)),
      ('noise', const Scene(side: 350, noise: 25, turn: 20)),
      ('blur', const Scene(side: 350, blur: 1.8, noise: 3)),
      ('a shadow', const Scene(side: 350, shadow: 0.6)),
      ('small modules', const Scene(side: 150, turn: 5)),
    ]) {
      test(name, () => expect(_textsIn(scene), [_product]));
    }

    test('a sticker on the lower half', () {
      expect(_textsIn(Scene(side: 350, damage: (u, v) => v > 0.45 ? 1 : null)), [_product]);
    });
  });

  test('decode reads all the codes, and the same code two times', () {
    final sheet = sheetOf([
      _symbolOf(_product, .ean13).toImage(scale: 2),
      _symbolOf('parcel 7', .code128).toImage(scale: 2),
      _symbolOf(_product, .ean13).toImage(scale: 2),
    ]);

    expect(_read(sheet).map((result) => result.text), unorderedEquals([_product, _product, 'parcel 7']));
    expect(_read(sheet, stopAtFirst: true), hasLength(1));
  });

  test('decode reads only the formats of the caller', () {
    final image = _symbolOf(_product, .ean13).toImage();

    expect(_read(image, formats: {.code128, .ean8}), isEmpty);
  });

  test('decode gives a UPC-A as an EAN-13 if the caller asks only for EAN-13', () {
    final result = _read(_symbolOf('036000291452', .upcA).toImage(), formats: {.ean13}).single;

    expect((result.format, result.text), (BarcodeFormat.ean13, '0036000291452'));
  });

  test('decode does not give the left half of an EAN-13 as a UPC-E', () {
    // Without the check for this, slanted lines read a UPC-E with the text 10217302 here.
    final results = _read(_symbolOf('2021730310748', .ean13).toImage(scale: 2, height: 30));

    expect(results.map((result) => result.text), ['2021730310748']);
  });

  test('the corners start at the top left of the upright code', () {
    final image = _symbolOf('96385074', .ean8).toImage(scale: 4, height: 50);
    final turned = CodeImage(
      width: image.width,
      height: image.height,
      data: .fromList(image.data.reversed.toList()),
      format: .grayscale,
    );
    final [topLeft, topRight, bottomRight, _] = _read(image).single.corners;
    final [turnedTopLeft, ...] = _read(turned).single.corners;

    expect([topLeft.x, topRight.x], [closeTo(28, 1), closeTo(image.width - 28, 1)]);
    expect([topLeft.y, bottomRight.y], [lessThan(10), greaterThan(image.height - 10)]);
    expect([turnedTopLeft.x, turnedTopLeft.y], [greaterThan(image.width - 30), greaterThan(image.height - 10)]);
  });

  test('decode finds nothing if one bar is wrong', () {
    // The bars are dark, so a dark column changes the widths. The check digit then does not agree.
    final image = _symbolOf(_product, .ean13).toImage();
    final wrong = mapPixels(image, (x, y) => x ~/ 4 == 11 + 3 + 2 ? 0 : image.data[y * image.width + x]);

    expect(_read(wrong), isEmpty);
  });

  test('decode finds nothing in noise, and in a Ring Code', () {
    final random = math.Random(4);
    final noise = Uint8List.fromList([for (var i = 0; i < 200 * 200; i++) random.nextInt(256)]);

    expect(_read(.new(width: 200, height: 200, data: noise, format: .grayscale)), isEmpty);
    expect(_read(encodeRing(text: _product * 4).valueOrNull!.toImage()), isEmpty);
  });

  test('decode returns a failure for an image that it cannot use', () {
    CodeResult<List<BarcodeResult>> decode(int side, int length) => BarcodeDecoder.decode(
      .new(width: side, height: side, data: Uint8List(length), format: .grayscale),
    );
    Matcher failsWith(CodeFailureReason reason) =>
        isA<CodeFailure<List<BarcodeResult>>>().having((f) => f.reason, 'reason', reason);

    expect(decode(100, 10), failsWith(.invalidImage));
    expect(decode(8, 64), failsWith(.imageTooSmall));
  });
}
