import 'dart:typed_data';

import 'package:pure_codes/pure_codes.dart';
import 'package:test/test.dart';

import 'ring/ring_test_utils.dart' show sheetOf;

const _product = '4006381333931';

CodeImage _barcode(String text, BarcodeFormat format) =>
    encodeBarcode(text: text, format: format).valueOrNull!.toImage(scale: 2, height: 40);

/// An image with a Code 128, an EAN-13 and a Ring Code.
final CodeImage _sheet = sheetOf([
  _barcode('parcel 7', .code128),
  _barcode(_product, .ean13),
  encodeRing(text: 'ring text').valueOrNull!.toImage(scale: 4),
]);

Map<CodeFormat, String> _read(CodeImage image, Set<CodeFormat> formats) => {
  for (final code in CodeDecoder.decode(image, formats: formats).valueOrNull ?? const <ScannedCode>[])
    code.format: code.text,
};

void main() {
  test('decode reads all the kinds of code without formats', () {
    final codes = CodeDecoder.decode(_sheet).valueOrNull ?? const [];

    expect(
      {for (final code in codes) code.format: code.text},
      {
        CodeFormat.code128: 'parcel 7',
        CodeFormat.ean13: _product,
        CodeFormat.ring: 'ring text',
      },
    );
    expect(codes.every((code) => code.corners.length == 4), isTrue);
  });

  test('decode reads only the formats of the caller', () {
    expect(_read(_sheet, {.ring}), {CodeFormat.ring: 'ring text'});
    expect(_read(_sheet, {.ean13, .ean8}), {CodeFormat.ean13: _product});
    expect(_read(_sheet, CodeFormat.barcodes).keys, unorderedEquals([CodeFormat.code128, CodeFormat.ean13]));
    expect(_read(_sheet, const {}), isEmpty);
  });

  test('decode does not read a disabled format', () {
    expect(_read(_sheet, CodeFormat.allExcept({.ean13})).keys, unorderedEquals([CodeFormat.code128, CodeFormat.ring]));
  });

  test('each format can be disabled without an effect on the others', () {
    final images = <CodeFormat, CodeImage>{
      .code128: _barcode('parcel 7', .code128),
      .gs1128: _barcode('0109506000134352', .gs1128),
      .ean13: _barcode(_product, .ean13),
      .ean8: _barcode('96385074', .ean8),
      .upcA: _barcode('036000291452', .upcA),
      .upcE: _barcode('01234565', .upcE),
      .ring: encodeRing(text: 'ring text').valueOrNull!.toImage(),
      .aztec: encodeAztec(text: 'aztec text').valueOrNull!.toImage(),
      .dataMatrix: encodeDataMatrix(text: 'matrix text').valueOrNull!.toImage(),
      for (final format in ArucoFormat.values) format: encodeAruco(id: 7, format: format).valueOrNull!.toImage(),
    };

    expect(images.keys, unorderedEquals(CodeFormat.all));
    for (final MapEntry(key: format, value: image) in images.entries) {
      expect(_read(image, {format}).keys, [format]);
      // The bars of a UPC-A are also those of an EAN-13.
      final others = _read(image, CodeFormat.allExcept({format})).keys;
      expect(others, format == CodeFormat.upcA ? [CodeFormat.ean13] : isEmpty, reason: '$format');
    }
  });

  test('decode does not give a part of an EAN-13 as a UPC-E if EAN-13 is disabled', () {
    final image = _barcode('2021730310748', .ean13);

    expect(_read(image, {.upcE}), isEmpty);
    expect(_read(image, CodeFormat.allExcept({.ean13})), isEmpty);
    expect(CodeDecoder.decode(image, formats: {.upcE}, stopAtFirst: true).valueOrNull, isEmpty);
  });

  test('decode stops after the first code', () {
    expect(CodeDecoder.decode(_sheet, stopAtFirst: true).valueOrNull, hasLength(1));
    // The scan must not stop at a code of a disabled format.
    final codes = CodeDecoder.decode(_sheet, formats: {.upcE, .ring}, stopAtFirst: true).valueOrNull;
    expect(codes?.single.text, 'ring text');
  });

  test('decode returns a failure for an image that it cannot use', () {
    final image = CodeImage(width: 100, height: 100, data: Uint8List(10), format: .grayscale);

    expect(
      CodeDecoder.decode(image, formats: const {}),
      isA<CodeFailure<List<ScannedCode>>>().having((f) => f.reason, 'reason', CodeFailureReason.invalidImage),
    );
  });
}
