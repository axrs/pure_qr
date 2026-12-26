import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_codes/pure_codes.dart';
import 'package:pure_codes/src/maxicode/maxi_code_text_decoder.dart';
import 'package:pure_codes/src/maxicode/maxi_code_text_encoder.dart';
import 'package:test/test.dart';

import '../../benchmark/scene.dart';
import '../ring/ring_test_utils.dart' show mapPixels, sampleText, sheetOf;

const _carrier = MaxiCodeCarrier(postalCode: '01523', country: 840, service: 1);

MaxiCodeSymbol _symbolOf(String text, {MaxiCodeCarrier? carrier, bool isStrong = false}) =>
    encodeMaxiCode(text: text, carrier: carrier, isStrong: isStrong).valueOrNull!;

List<MaxiCodeResult> _read(CodeImage image) => MaxiCodeDecoder.decode(image).valueOrNull ?? const [];

List<String> _readScene(Scene scene) {
  final image = scene.photograph(squareLabelOf(_symbolOf(sampleText).toBitmap()), math.Random(1));
  return [for (final result in _read(image)) result.text];
}

void main() {
  group('decode reads the text of a code:', () {
    for (final (name, text) in [
      ('one letter', 'A'),
      ('all the sets', 'CAPS AND lowercase, 0123456789. {x} \u0001\u0002 ÀÉÎ àéî ß'),
      ('UTF-8', 'Zażółć 漢字 😀'),
      ('many digits', '0123456789' * 13),
      ('a full code', 'A' * 93),
    ]) {
      test(name, () {
        final result = _read(_symbolOf(text).toImage()).single;

        expect((result.text, result.mode, result.carrier, result.repairedWords), (text, 4, null, 0));
      });
    }
  });

  test('decode gives the postal code, the country and the service', () {
    const letters = MaxiCodeCarrier(postalCode: 'B1050', country: 56, service: 999);
    final digits = _read(_symbolOf('TEXT', carrier: _carrier).toImage()).single;
    final withLetters = _read(_symbolOf('', carrier: letters).toImage()).single;

    expect((digits.text, digits.mode, digits.carrier), ('TEXT', 2, _carrier));
    expect((withLetters.text, withLetters.mode, withLetters.carrier), ('', 3, letters));
    expect(_carrier.hashCode, digits.carrier.hashCode);
    expect('$digits', contains('MaxiCodeCarrier(01523, country: 840, service: 1)'));
  });

  test('decode reads a strong code', () {
    final result = _read(_symbolOf(sampleText.substring(0, 60), isStrong: true).toImage()).single;

    expect((result.text, result.mode), (sampleText.substring(0, 60), 5));
  });

  test('decode gives the corners of a turned code', () {
    final image = _symbolOf(sampleText).toImage(border: 0);
    final sheet = sheetOf([image]);
    final turned = mapPixels(sheet, (x, y) => sheet.data[sheet.data.length - 1 - (y * sheet.width + x)]);
    void expectCorners(CodeImage photo, List<(int, int)> expected) {
      final corners = _read(photo).single.corners;
      for (final (i, (x, y)) in expected.indexed) {
        expect(corners[i].x, closeTo(x, 3));
        expect(corners[i].y, closeTo(y, 3));
      }
    }

    final (right, bottom) = (24 + image.width, 24 + image.height);
    expectCorners(sheet, [(24, 24), (right, 24), (right, bottom), (24, bottom)]);
    expectCorners(turned, [(right, bottom), (24, bottom), (24, 24), (right, 24)]);
  });

  test('decode reads all the codes of an image, and stopAtFirst only one', () {
    final sheet = sheetOf([_symbolOf('first').toImage(), _symbolOf('second').toImage(scale: 6)]);

    expect({for (final result in _read(sheet)) result.text}, {'first', 'second'});
    expect(MaxiCodeDecoder.decode(sheet, stopAtFirst: true).valueOrNull, hasLength(1));
  });

  group('decode reads a photo with', () {
    for (final (name, scene) in [
      ('small modules', const Scene(side: 65, turn: 40)),
      ('blur', const Scene(blur: 2, turn: 40)),
      ('noise', const Scene(noise: 90, turn: 10)),
      ('a tilt', const Scene(tilt: 55, turn: 30, noise: 6)),
      ('no border', const Scene(paper: 20, turn: 100, noise: 6)),
      ('a sticker', Scene(turn: 20, damage: (u, v) => u > 0.8 && v > 0.8 ? 1 : null)),
    ]) {
      test(name, () => expect(_readScene(scene), [sampleText]));
    }
  });

  test('decode finds no code in noise and in rings with no data', () {
    final random = math.Random(1);
    final noise = CodeImage(
      width: 200,
      height: 200,
      data: Uint8List.fromList([for (var i = 0; i < 40000; i++) random.nextInt(256)]),
      format: .grayscale,
    );
    final rings = mapPixels(noise, (x, y) {
      final radius = math.sqrt((x - 100) * (x - 100) + (y - 100) * (y - 100)) / 8;
      return radius < 4.4 && radius % 1.52 > 0.6 ? 0 : 255;
    });

    expect(_read(noise), isEmpty);
    expect(_read(rings), isEmpty);
  });

  test('decode gives a failure for an image that is not correct', () {
    final image = CodeImage(width: 10, height: 10, data: Uint8List(3), format: .grayscale);

    expect(MaxiCodeDecoder.decode(image).valueOrNull, isNull);
  });

  test('the words of a text give the same text', () {
    final random = math.Random(7);
    for (var i = 0; i < 300; i++) {
      final text = String.fromCharCodes([for (var k = 0; k <= random.nextInt(30); k++) random.nextInt(128)]);

      expect(maxiTextOf(maxiWordsOf(text, count: 93)!), text);
    }
  });

  test('maxiTextOf reads long numbers of a character set, and gives null for a text that stops', () {
    // The number 26 with 1, 2, 3 and 4 words, and then `é` in UTF-8 from the sets C and D.
    for (final number in [
      [26],
      [32, 26],
      [48, 0, 26],
      [56, 0, 0, 26],
    ]) {
      expect(maxiTextOf([27, ...number, 60, 3, 1]), isNotNull);
    }
    expect(maxiTextOf([27]), isNull);
    expect(maxiTextOf([27, 32]), isNull);
    expect(maxiTextOf([31, 1, 2]), isNull);
  });
}
