import 'dart:typed_data';

import 'package:groove/groove.dart';
import 'package:test/test.dart';

import 'photo.dart';

void main() {
  for (final size in GrooveSize.values) {
    test('reads the line ${size.label} from a photo', () {
      final text = 'Side A, ${size.label}';
      final reading = readGroove(takePhoto(printDisc(GrooveDisc.encode(TextMessage(text), size)!), goodShot, 1));
      expect(reading, isA<GrooveRead>());
      reading as GrooveRead;
      expect(reading.size, size);
      expect((reading.message as TextMessage).text, text);
    });
  }

  test('reads a disc with dirt on curled paper, not in the center of the photo', () {
    const shot = (diameter: 900.0, tilt: 0.4, blur: 1.0, noise: 6.0, lens: 0.01, curl: 0.2, dirt: 0.2, offset: 0.1);
    final disc = GrooveDisc.encode(const TextMessage('Side B'), GrooveSize.medium)!;
    expect(readGroove(takePhoto(printDisc(disc, spread: 0.03), shot, 7)), isA<GrooveRead>());
  });

  test('tells that a disc is there if the photo is not sharp', () {
    const shot = (diameter: 700.0, tilt: 0.1, blur: 1.8, noise: 4.0, lens: 0.0, curl: 0.0, dirt: 0.0, offset: 0.0);
    final disc = GrooveDisc.encode(const TextMessage('Side B'), GrooveSize.extraFine)!;
    final reading = readGroove(takePhoto(printDisc(disc), shot, 1));
    expect(reading, isA<GrooveUnclear>());
    expect((reading as GrooveUnclear).pixels, closeTo(700, 60));
  });

  test('finds no disc in an empty photo', () {
    expect(readGroove(GrayImage(400, 300, Uint8List(400 * 300))), isA<GrooveMissing>());
  });

  test('finds no disc in a target of rings', () {
    final target = takePhoto(
      (x, y) => (x * x + y * y) < 0.01 || (x * x + y * y) > 0.9 && x * x + y * y < 1,
      goodShot,
      2,
    );
    expect(readGroove(target), isA<GrooveMissing>());
  });
}
