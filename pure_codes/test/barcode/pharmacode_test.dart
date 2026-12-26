import 'dart:math' as math;

import 'package:pure_codes/pure_codes.dart';
import 'package:test/test.dart';

import '../../benchmark/scene.dart';

BarcodeSymbol? _symbolOf(String text) => encodeBarcode(text: text, format: .pharmacode).valueOrNull;

List<String> _read(CodeImage image, {Set<BarcodeFormat> formats = const {.pharmacode}}) => [
  for (final result in BarcodeDecoder.decode(image, formats: formats).valueOrNull ?? const <BarcodeResult>[])
    result.text,
];

CodeImage _photoOf(String text, {double turn = 0}) {
  final label = labelOf(_symbolOf(text)!);
  return Scene(side: 4.0 * label.width, turn: turn, noise: 5).photograph(label, math.Random(3));
}

void main() {
  test('the bars are those of the examples of the generator Zint', () {
    String? modulesOf(String text) =>
        _symbolOf(text)?.widths.indexed.map((entry) => (entry.$1.isEven ? '1' : '0') * entry.$2).join();
    expect(modulesOf('3'), '1001');
    expect(modulesOf('5'), '111001');
    expect(modulesOf('123456'), '1110011100111001001001001110010010011100100100100100100111');
    expect(modulesOf('131070'), List.filled(16, '111').join('00'));
  });

  test('the encoder fails for a text that is not a number from 3 to 131070', () {
    for (final text in ['', '2', '131071', '9999999', '12A', '-5']) {
      expect(_symbolOf(text), isNull, reason: text);
    }
  });

  test('decode reads numbers with 4 to 16 bars', () {
    for (final text in ['15', '16', '30', '4711', '20000', '65535', '123456', '131070']) {
      expect(_read(_symbolOf(text)!.toImage()), [text]);
    }
  });

  test('decode reads from left to right, or from top to bottom', () {
    for (final turn in [-60.0, -20.0, 0.0, 45.0, 90.0]) {
      expect(_read(_photoOf('123456', turn: turn)), ['123456'], reason: '$turn');
    }
    // From the other side, the same bars are a different number.
    expect(_read(_photoOf('123456', turn: 180)), ['98886']);
  });

  test('decode does not look for a Pharmacode if the caller does not ask for it', () {
    final image = _symbolOf('123456')!.toImage();
    expect(BarcodeDecoder.decode(image).valueOrNull, isEmpty);
    expect(CodeDecoder.decode(image, formats: CodeFormat.barcodes).valueOrNull, isEmpty);
    expect(CodeFormat.all, isNot(contains(CodeFormat.pharmacode)));
    expect(BarcodeFormat.defaults.length, BarcodeFormat.values.length - 1);
  });

  test('decode does not give a part of a different barcode', () {
    final image = encodeBarcode(text: '4006381333931', format: .ean13).valueOrNull!.toImage();
    expect(_read(image, formats: {.ean13, .pharmacode}), ['4006381333931']);
  });

  test('decode does not give bars that are too short', () {
    expect(_read(_symbolOf('4711')!.toImage(height: 4)), isEmpty);
  });
}
