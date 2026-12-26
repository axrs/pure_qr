import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_codes/pure_codes.dart';
import 'package:pure_codes/src/core/bitmap_image.dart';
import 'package:pure_codes/src/pdf417/pdf417_table.dart';
import 'package:test/test.dart';

import '../../benchmark/scene.dart';
import '../ring/ring_test_utils.dart' show mapPixels, sampleText, sheetOf;

Pdf417Symbol _symbolOf(String text, {int? columns, int? errorLevel}) =>
    encodePdf417(text: text, columns: columns, errorLevel: errorLevel).valueOrNull!;

List<Pdf417Result> _read(CodeImage image) => Pdf417Decoder.decode(image).valueOrNull ?? const [];

void main() {
  group('decode reads the text of a code:', () {
    for (final (name, text, columns) in [
      ('one letter', 'A', null),
      ('all the sets', 'CAPITALS AND lowercase text, 0123456789. {x} @\t~', null),
      ('UTF-8', 'Zażółć 漢字 😀', null),
      ('many digits', '0123456789' * 20, null),
      ('one column', 'One column', 1),
      ('30 columns', 'Text, 123. ' * 8, 30),
      ('a large code', 'a9B' * 280, null),
    ]) {
      test(name, () {
        final code = _symbolOf(text, columns: columns);
        final result = _read(code.toImage()).single;

        expect(result.text, text);
        expect((result.rows, result.columns, result.errorLevel), (code.rows, code.columns, code.errorLevel));
        expect((result.repairedWords, result.format), (0, CodeFormat.pdf417));
      });
    }
  });

  test('decode gives the corners of a turned code', () {
    final code = _symbolOf(sampleText);
    final image = code.toImage(border: 0);
    final sheet = sheetOf([image]);
    final turned = mapPixels(sheet, (x, y) => sheet.data[sheet.data.length - 1 - y * sheet.width - x]);
    final corners = _read(sheet).single.corners;
    final turnedCorners = _read(turned).single.corners;

    expect(corners[1].x - corners[0].x, closeTo(image.width, 4));
    expect(corners[3].y - corners[0].y, closeTo(image.height, 8));
    expect(turnedCorners.first.x, closeTo(sheet.width - corners.first.x, 4));
    expect(turnedCorners.first.y, closeTo(sheet.height - corners.first.y, 8));
  });

  test('decode reads each code on a sheet one time', () {
    final sheet = sheetOf([
      for (final text in ['first', 'second', 'third']) _symbolOf(text).toImage(),
    ]);

    expect(_read(sheet).map((code) => code.text), unorderedEquals(['first', 'second', 'third']));
    expect(Pdf417Decoder.decode(sheet, stopAtFirst: true).valueOrNull, hasLength(1));
  });

  test('decode repairs damage, and gives no wrong text', () {
    final code = _symbolOf(sampleText, errorLevel: 4);
    CodeImage withPatch(int width) {
      final bitmap = code.toBitmap();
      final size = (width: width, height: 12);
      return imageOfBitmap((bitmap..rectV(c: (x: 45, y: 8), size: size, v: false)).scale(factor: 4));
    }

    final result = _read(withPatch(30)).single;
    expect((result.text, result.repairedWords > 0), (sampleText, true));
    for (var width = 40; width < 100; width += 10) {
      expect(_read(withPatch(width)).map((code) => code.text), everyElement(sampleText));
    }
  });

  test('decode reads a code whose number of rows is 3 too small', () {
    // Some generators write a number of rows that is 3 too small, in the words at the sides.
    final code = _symbolOf('0123456789 abcdefghijklm', columns: 2, errorLevel: 2);
    final rows = code.rows;
    List<int> wordOf(int row) => kPdf417Widths[row % 3][30 * (row ~/ 3) + (rows - 3) ~/ 3];
    final other = Pdf417Symbol(
      columns: 2,
      errorLevel: 2,
      widths: [
        for (final (row, widths) in code.widths.indexed)
          switch (row % 3) {
            0 => [...widths.take(8), ...wordOf(row), ...widths.skip(16)],
            1 => [...widths.take(widths.length - 17), ...wordOf(row), ...widths.skip(widths.length - 9)],
            _ => widths,
          },
      ],
    );
    final result = _read(other.toImage()).single;

    expect(rows % 3, isNot(0));
    expect('${other.widths}', isNot('${code.widths}'));
    expect((result.text, result.rows), ('0123456789 abcdefghijklm', rows));
  });

  test('decode reads simulated photos', () {
    final label = squareLabelOf(_symbolOf(sampleText).toBitmap());
    final side = 3.0 * label.width;
    final photos = {
      'tilt': Scene(side: side, turn: 0.4, tilt: 50, noise: 6),
      'blur': Scene(side: side, turn: 2, blur: 1.8, noise: 3),
      'noise': Scene(side: side, turn: 4, noise: 30),
      'shadow': Scene(side: side, turn: 1, shadow: 0.6, noise: 6),
    };
    for (final MapEntry(key: name, value: scene) in photos.entries) {
      final results = _read(scene.photograph(label, math.Random(1)));
      expect(results.map((code) => code.text), [sampleText], reason: name);
    }
  });

  test('decode finds no code in noise, and gives a failure for an image that it cannot use', () {
    final random = math.Random(1);
    final noise = Uint8List.fromList([for (var i = 0; i < 300 * 300; i++) random.nextInt(256)]);

    expect(_read(CodeImage(width: 300, height: 300, data: noise, format: .grayscale)), isEmpty);
    expect(
      Pdf417Decoder.decode(CodeImage(width: 100, height: 100, data: Uint8List(10), format: .grayscale)).valueOrNull,
      isNull,
    );
  });
}
