import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_codes/pure_codes.dart';
import 'package:pure_qr/pure_qr.dart' show QrDecoder;
import 'package:test/test.dart';

import '../../benchmark/qr_codes.dart';
import '../../benchmark/ring/scene.dart';
import 'ring_test_utils.dart';

void main() {
  group('RingDecoder reads', () {
    final texts = {
      'an empty text': '',
      'digits': '0123456789' * 4,
      'capitals': 'HELLO WORLD 123',
      'a URL': sampleText,
      'characters outside ASCII': 'Grüße, 日本語, 🎉',
      'a long text': List.generate(900, (i) => '${i * i % 977} ').join(),
    };
    for (final MapEntry(key: name, value: text) in texts.entries) {
      test(name, () {
        final results = readRings(sheetOf([ringOf(text).toImage(scale: 4)]));

        expect(results.map((result) => result.text), [text]);
      });
    }

    final scenes = {
      'a turned code': const Scene(turn: 33),
      'a tilted code': const Scene(tilt: 65, turn: 20),
      'a code on bent paper': const Scene(side: 320, curve: 45, tilt: 20, turn: 30),
      'a code that is not sharp': const Scene(blur: 5, turn: 10),
      'a code with much noise': const Scene(noise: 60, turn: 70),
      'a very small code': const Scene(side: 60, turn: 5),
      'a code with a white sticker': Scene(turn: 15, damage: (u, v) => _isNear(u, v, 0.4, 0.5, 0.22) ? 1 : null),
      'a code with a black sticker on a corner': Scene(damage: (u, v) => _isNear(u, v, 0.1, 0.1, 0.2) ? 0 : null),
      'a code with a missing corner': Scene(turn: 200, damage: (u, v) => u + v < 0.4 ? 1 : null),
      'a code with a scratch through the rings': Scene(damage: (u, v) => (u - v).abs() < 0.01 ? 1 : null),
    };
    for (final MapEntry(key: name, value: scene) in scenes.entries) {
      test(name, () {
        expect(readScene(scene), [sampleText]);
      });
    }

    test('a code with no border on black paper', () {
      expect(readScene(const Scene(paper: 20, turn: 12), border: 0), [sampleText]);
    });
  });

  test('decode reads all the codes of an image', () {
    final sheet = sheetOf([
      for (final text in ['one', 'two', 'three']) ringOf(text).toImage(scale: 4),
    ]);

    expect(readRings(sheet).map((result) => result.text), unorderedEquals(['one', 'two', 'three']));
  });

  test('decode with stopAtFirst returns one code', () {
    final sheet = sheetOf([ringOf('one').toImage(scale: 4), ringOf('two').toImage(scale: 4)]);

    expect(RingDecoder.decode(sheet, stopAtFirst: true).valueOrNull, hasLength(1));
  });

  test('decode reads a mirror image, and says so', () {
    final image = sheetOf([ringOf(sampleText).toImage(scale: 4)]);
    final mirrored = mapPixels(image, (x, y) => image.data[y * image.width + image.width - 1 - x]);

    final [result] = readRings(mirrored);

    expect((result.text, result.isMirrored, result.isInverted), (sampleText, true, false));
  });

  test('decode reads a light code on a dark background, and says so', () {
    final image = sheetOf([ringOf(sampleText).toImage(scale: 4)]);
    final negative = mapPixels(image, (x, y) => 255 - image.data[y * image.width + x]);

    final [result] = readRings(negative);

    expect((result.text, result.isMirrored, result.isInverted), (sampleText, false, true));
  });

  test('the corners start at the top left corner of the upright code', () {
    final image = sheetOf([ringOf('corner').toImage(scale: 4, border: 0)]);
    final upsideDown = mapPixels(image, (x, y) => image.data[image.data.length - 1 - y * image.width - x]);

    final [result] = readRings(upsideDown);

    // The code has 22 modules of 4 pixels, after a margin of 24 pixels.
    expect(result.corners.first.x, closeTo(112, 0.5));
    expect(result.corners.first.y, closeTo(112, 0.5));
    expect(result.corners[2].x, closeTo(24, 0.5));
  });

  test('decode counts the words that it repaired', () {
    final code = ringOf(sampleText).toBitmap();
    final clean = const Scene().photograph(code, math.Random(1));
    final dirty = Scene(damage: (u, v) => _isNear(u, v, 0.5, 0.5, 0.1) ? 1 : null).photograph(code, math.Random(1));

    expect(readRings(clean).single.repairedWords, 0);
    expect(readRings(dirty).single.repairedWords, greaterThan(0));
  });

  test('decode finds no code in a QR code, and QrDecoder finds no code in a Ring Code', () {
    CodeImage photograph(Bitmap code) => const Scene().photograph(code, math.Random(1));
    final qrImage = photograph(qrBitmapOf(sampleText));
    final ringImage = photograph(ringOf(sampleText).toBitmap(border: 4));

    expect(QrDecoder.decode(qrImageOf(qrImage)).valueOrNull?.single.text, sampleText);
    expect(readRings(qrImage), isEmpty);
    expect(QrDecoder.decode(qrImageOf(ringImage)).valueOrNull, isEmpty);
  });

  test('decode finds no code in noise', () {
    final random = math.Random(4);
    final noise = Uint8List.fromList([for (var i = 0; i < 200 * 200; i++) random.nextInt(256)]);

    expect(readRings(.new(width: 200, height: 200, data: noise, format: .grayscale)), isEmpty);
  });

  test('decode returns a failure for an image with too little data', () {
    final image = CodeImage(width: 100, height: 100, data: Uint8List(10), format: .rgba);

    expect(
      RingDecoder.decode(image),
      isA<CodeFailure<Object>>().having((f) => f.reason, 'reason', CodeFailureReason.invalidImage),
    );
  });

  test('decode returns a failure for a very small image', () {
    final image = CodeImage(width: 8, height: 8, data: Uint8List(64), format: .grayscale);

    expect(
      RingDecoder.decode(image),
      isA<CodeFailure<Object>>().having((f) => f.reason, 'reason', CodeFailureReason.imageTooSmall),
    );
  });
}

bool _isNear(double u, double v, double x, double y, double radius) =>
    (u - x) * (u - x) + (v - y) * (v - y) < radius * radius;
