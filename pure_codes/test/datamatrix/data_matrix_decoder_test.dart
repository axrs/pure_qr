import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_codes/pure_codes.dart';
import 'package:pure_codes/src/datamatrix/data_matrix_text_decoder.dart';
import 'package:test/test.dart';

import '../../benchmark/scene.dart';
import '../ring/ring_test_utils.dart' show mapPixels, sampleText, sheetOf;

DataMatrixSymbol _symbolOf(String text, {DataMatrixShape shape = .square}) =>
    encodeDataMatrix(text: text, shape: shape).valueOrNull!;

List<DataMatrixResult> _read(CodeImage image) => DataMatrixDecoder.decode(image).valueOrNull ?? const [];

void main() {
  group('decode reads the text of a code:', () {
    for (final (name, text) in [
      ('one letter', 'A'),
      ('all the sets', 'CAPITALS AND lowercase text, 0123456789. {x} @\t~'),
      ('UTF-8', 'Zażółć 漢字 😀'),
      ('a long group of bytes', 'é' * 160),
      ('a code with 4 regions', 'Text, 123. ' * 8),
      ('a code with many blocks', 'a9B' * 300),
      ('the largest code', '1' * 3116),
    ]) {
      test(name, () {
        final code = _symbolOf(text);
        final result = _read(code.toImage(scale: 4)).single;

        expect(result.text, text);
        expect((result.rows, result.columns, result.repairedWords), (code.rows, code.columns, 0));
      });
    }
  });

  test('decode reads each rectangle', () {
    for (final length in [10, 20, 32, 44, 64, 98]) {
      final code = _symbolOf('7' * length, shape: .rectangle);
      final result = _read(code.toImage(scale: 5)).single;

      expect((result.text, result.rows, result.columns), ('7' * length, code.rows, code.columns));
    }
  });

  test('decode shows if the text is GS1 data', () {
    const text = '010950600013435217261231\u001D10ABC';
    final result = _read(encodeDataMatrix(text: text, isGs1: true).valueOrNull!.toImage()).single;

    expect((result.text, result.isGs1), (text, true));
    expect(_read(_symbolOf(text).toImage()).single.isGs1, isFalse);
  });

  test('decode gives the corners of a turned and of a mirrored code', () {
    final image = _symbolOf(sampleText).toImage(border: 0, scale: 6);
    final side = image.width;
    final sheet = sheetOf([image]);
    final width = sheet.width;
    CodeImage moved(int Function(int x, int y) indexOf) => mapPixels(sheet, (x, y) => sheet.data[indexOf(x, y)]);

    List<(int, int)> cornersOf(DataMatrixResult code) => [
      for (final (:x, :y) in code.corners) (((x - 24) / side).round(), ((y - 24) / side).round()),
    ];
    final upright = _read(sheet).single;
    expect(cornersOf(upright), [(0, 0), (1, 0), (1, 1), (0, 1)]);
    expect(upright.isMirrored, isFalse);
    final turned = _read(moved((x, y) => (width - 1 - x) * width + y)).single;
    expect(cornersOf(turned), [(1, 0), (1, 1), (0, 1), (0, 0)]);
    final mirrored = _read(moved((x, y) => y * width + width - 1 - x)).single;
    expect(cornersOf(mirrored), [(1, 0), (0, 0), (0, 1), (1, 1)]);
    expect(mirrored.isMirrored, isTrue);
  });

  test('decode reads a light code on a dark background', () {
    final sheet = sheetOf([_symbolOf(sampleText).toImage(scale: 5)]);
    final result = _read(mapPixels(sheet, (x, y) => 255 - sheet.data[y * sheet.width + x])).single;

    expect((result.text, result.isInverted), (sampleText, true));
  });

  test('decode reads all the codes, or the first one', () {
    final texts = ['first', 'second code', 'third'];
    final sheet = sheetOf([for (final text in texts) _symbolOf(text).toImage(scale: 4)]);

    expect(_read(sheet).map((code) => code.text), unorderedEquals(texts));
    expect(DataMatrixDecoder.decode(sheet, stopAtFirst: true).valueOrNull, hasLength(1));
  });

  group('decode reads a photo with', () {
    for (final (name, scene) in [
      ('a tilt', const Scene(tilt: 55, turn: 33, noise: 6)),
      ('blur', const Scene(blur: 2.5, turn: 20)),
      ('noise', const Scene(noise: 40, turn: 200)),
      ('a corner that is missing', Scene(turn: 10, noise: 6, damage: (u, v) => 1 - u + v < 0.2 ? 1 : null)),
      ('small modules', const Scene(side: 80, turn: 15)),
      ('a dark table next to the code', const Scene(paper: 20, turn: 70, noise: 6)),
    ]) {
      test(name, () {
        final image = scene.photograph(_symbolOf(sampleText).toBitmap(), math.Random(1));

        expect(_read(image).map((code) => code.text), [sampleText]);
      });
    }
  });

  test('decode repairs damage, and gives no text if there is too much of it', () {
    final sheet = sheetOf([_symbolOf(sampleText).toImage(scale: 6)]);
    CodeImage stained(int side) => mapPixels(sheet, (x, y) {
      final isStain = x > 70 && y > 70 && x < 70 + side && y < 70 + side;
      return isStain ? 0 : sheet.data[y * sheet.width + x];
    });

    final repaired = _read(stained(36)).single;
    expect((repaired.text, repaired.repairedWords > 0), (sampleText, true));
    expect(_read(stained(140)), isEmpty);
  });

  test('decode finds no code in noise', () {
    final random = math.Random(4);
    final empty = CodeImage(width: 200, height: 200, data: Uint8List(200 * 200), format: .grayscale);

    expect(_read(empty), isEmpty);
    expect(_read(mapPixels(empty, (x, y) => random.nextInt(256))), isEmpty);
  });

  test('decode returns a failure for an image that it cannot use', () {
    final image = CodeImage(width: 100, height: 100, data: Uint8List(10), format: .grayscale);

    expect(
      DataMatrixDecoder.decode(image),
      isA<CodeFailure<List<DataMatrixResult>>>().having((f) => f.reason, 'reason', CodeFailureReason.invalidImage),
    );
  });

  group('the text decoder', () {
    test('reads the modes that the encoder does not use', () {
      // ANSI X12: the values of A, B, C and of the asterisk, a digit and the space.
      final (abc, other) = (1600 * 14 + 40 * 15 + 16 + 1, 1600 * 1 + 40 * 5 + 3 + 1);
      expect(dataMatrixTextOf([238, abc >> 8, abc & 255, other >> 8, other & 255, 254, 66]), 'ABC*1 A');
      // EDIFACT: D, A, T, A, and then the end and one more letter in ASCII.
      expect(dataMatrixTextOf([240, 0x10, 0x15, 0x01, 0x7C, 66, 129]), 'DATAA');
    });

    test('reads the short form of a message', () {
      expect(dataMatrixTextOf([236, 66, 129]), '[)>\x1E05\x1DA\x1E\x04');
      expect(dataMatrixTextOf([237, 66]), '[)>\x1E06\x1DA\x1E\x04');
    });

    test('reads the functions', () {
      expect(dataMatrixTextOf([233, 1, 2, 3, 66]), 'A');
      expect(dataMatrixTextOf([234, 66]), 'A');
      expect(dataMatrixTextOf([66, 232, 67]), 'A\u001DB');
      expect(dataMatrixTextOf([235, 106]), 'é');
      expect(dataMatrixTextOf([241, 128, 1, 66]), 'A');
      expect(dataMatrixTextOf([241, 192, 1, 1, 66]), 'A');
    });

    test('returns null for words that are not permitted', () {
      for (final words in [
        [0, 66],
        [250, 66],
        [254, 66],
        [235],
        [231],
        [231, 200, 1],
        [241],
        [230, 0, 0],
        [230, 255, 255],
      ]) {
        expect(dataMatrixTextOf(words), isNull, reason: '$words');
      }
    });
  });
}
