import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_codes/pure_codes.dart';
import 'package:pure_codes/src/aztec/aztec_text_decoder.dart';
import 'package:test/test.dart';

import '../../benchmark/scene.dart';
import '../ring/ring_test_utils.dart' show mapPixels, sampleText, sheetOf;

AztecSymbol _symbolOf(String text, {int minParityPercent = 23}) =>
    encodeAztec(text: text, minParityPercent: minParityPercent).valueOrNull!;

List<AztecResult> _read(CodeImage image) => AztecDecoder.decode(image).valueOrNull ?? const [];

List<String> _readScene(Scene scene) => [
  for (final code in _read(scene.photograph(_symbolOf(sampleText).toBitmap(), math.Random(1)))) code.text,
];

/// Returns the text of [bits], in words of 8 bits that need no other bits.
String? _textOf(String bits) {
  final all = bits.padRight((bits.length / 7).ceil() * 7, '1');
  // The last bit of each word is different from the others, so no word has only one color.
  final words = <int>[];
  for (var i = 0; i < all.length;) {
    final start = all.substring(i, i + 7 > all.length ? all.length : i + 7).padRight(7, '1');
    final isEqual = !start.contains('0') || !start.contains('1');
    final last = isEqual ? (start[0] == '0' ? '1' : '0') : (i + 7 < all.length ? all[i + 7] : '1');
    words.add(int.parse('$start$last', radix: 2));
    i += isEqual ? 7 : 8;
  }
  return aztecTextOf(words, wordBits: 8);
}

void main() {
  group('decode reads the text of a code:', () {
    for (final (name, text) in [
      ('one letter', 'A'),
      ('all the modes', r'Upper lower 123,45. A: b; {x} \ @ 7'),
      ('control characters', 'a\t\x1Db\r\nc\x7F'),
      ('UTF-8', 'Zażółć 漢字 😀'),
      ('a long group of bytes', 'é' * 60),
      ('a code with a reference grid', 'Text, 123. ' * 40),
      ('a large code', 'a9B' * 500),
    ]) {
      test(name, () {
        final code = _symbolOf(text);
        final result = _read(code.toImage(scale: 4)).single;

        expect(result.text, text);
        expect((result.size, result.layers, result.isCompact), (code.size, code.layers, code.isCompact));
        expect(result.repairedWords, 0);
      });
    }
  });

  test('decode gives the corners of a turned and of a mirrored code', () {
    final image = _symbolOf(sampleText).toImage(border: 0, scale: 6);
    final side = image.width;
    final sheet = sheetOf([image]);
    final width = sheet.width;
    CodeImage moved(int Function(int x, int y) indexOf) => mapPixels(sheet, (x, y) => sheet.data[indexOf(x, y)]);

    List<(int, int)> cornersOf(AztecResult code) => [
      for (final (:x, :y) in code.corners) (((x - 24) / side).round(), ((y - 24) / side).round()),
    ];
    final upright = _read(sheet).single;
    expect(cornersOf(upright), [(0, 0), (1, 0), (1, 1), (0, 1)]);
    expect(upright.isMirrored, false);
    final turned = _read(moved((x, y) => (width - 1 - x) * width + y)).single;
    expect(cornersOf(turned), [(1, 0), (1, 1), (0, 1), (0, 0)]);
    expect(turned.isMirrored, false);
    final mirrored = _read(moved((x, y) => y * width + width - 1 - x)).single;
    expect(cornersOf(mirrored), [(1, 0), (0, 0), (0, 1), (1, 1)]);
    expect(mirrored.isMirrored, true);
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
    expect(AztecDecoder.decode(sheet, stopAtFirst: true).valueOrNull, hasLength(1));
  });

  group('decode reads a photo with', () {
    for (final (name, scene) in [
      ('a tilt', const Scene(tilt: 50, turn: 33, noise: 6)),
      ('blur', const Scene(blur: 3, turn: 20)),
      ('noise', const Scene(noise: 40, turn: 200)),
      ('a corner that is missing', Scene(turn: 10, damage: (u, v) => u + v < 0.35 ? 1 : null)),
      ('small modules', const Scene(side: 80, turn: 15)),
    ]) {
      test(name, () => expect(_readScene(scene), [sampleText]));
    }
  });

  test('decode repairs damage, and gives no text if there is too much of it', () {
    final sheet = sheetOf([_symbolOf(sampleText, minParityPercent: 40).toImage(scale: 6)]);
    CodeImage stained(int side) => mapPixels(
      sheet,
      (x, y) => x > 40 && y > 40 && x < 40 + side && y < 40 + side ? 0 : sheet.data[y * sheet.width + x],
    );

    final repaired = _read(stained(40)).single;
    expect((repaired.text, repaired.repairedWords > 0), (sampleText, true));
    expect(_read(stained(140)), isEmpty);
  });

  test('decode finds no code in an empty image or in noise', () {
    final random = math.Random(4);
    final empty = CodeImage(
      width: 200,
      height: 200,
      data: Uint8List(200 * 200)..fillRange(0, 200 * 200, 200),
      format: .grayscale,
    );

    expect(_read(empty), isEmpty);
    expect(_read(mapPixels(empty, (x, y) => random.nextInt(256))), isEmpty);
  });

  test('decode returns a failure for an image that it cannot use', () {
    final image = CodeImage(width: 100, height: 100, data: Uint8List(10), format: .grayscale);

    expect(
      AztecDecoder.decode(image),
      isA<CodeFailure<List<AztecResult>>>().having((f) => f.reason, 'reason', CodeFailureReason.invalidImage),
    );
  });

  group('the text decoder', () {
    // The codes 0 and 0 in the first two modes start a function. The next 3 bits are the number of its digits.
    const function = '0000000000';

    test(
      'reads FNC1 as the character of GS1',
      () => expect(
        _textOf(
          '00010${function}000'
          '00011',
        ),
        'A\u001DB',
      ),
    );

    test('uses the character set of the code, or Latin-1 for bytes that are not UTF-8', () {
      const accent =
          '11111'
          '00001'
          '11101001';
      expect(_textOf('00010$accent'), 'Aé');
      // The digits 2 and 6 select UTF-8, where this byte alone is not permitted.
      expect(
        _textOf(
          '${function}010'
          '0100'
          '1000$accent',
        ),
        startsWith('\uFFFD'),
      );
    });

    test('returns null for a function that is not permitted', () {
      expect(
        _textOf(
          '${function}111'
          '00010',
        ),
        isNull,
      );
      expect(
        _textOf(
          '${function}001'
          '0000'
          '00010',
        ),
        isNull,
      );
    });

    test('returns null for a word with only one color', () {
      expect(aztecTextOf([0], wordBits: 6), isNull);
      expect(aztecTextOf([63], wordBits: 6), isNull);
    });
  });
}
