import 'dart:convert';
import 'dart:typed_data';

import 'package:groove/groove.dart';
import 'package:test/test.dart';

void main() {
  test('makes the same disc on each platform', () {
    // A change of these numbers makes the discs that are already on paper useless.
    final sums = [
      for (final size in GrooveSize.values) checkSum(_disc(size).levels, size.layout.cellCount).toRadixString(16),
    ];
    expect(sums, _sums);
  });

  test('gives each size more room than the one before', () {
    expect([for (final size in GrooveSize.values) size.capacity], [936, 4061, 7035, 11033]);
  });

  test('chooses the widest line that fits', () {
    expect(TextMessage('a' * 900).bestSize, GrooveSize.bold);
    expect(TextMessage('a' * 1000).bestSize, GrooveSize.medium);
    expect(TextMessage('a' * 12000).bestSize, isNull);
    expect(GrooveDisc.encode(TextMessage('a' * 1000), GrooveSize.bold), isNull);
  });

  test('repairs bits that are not correct', () {
    final layout = GrooveSize.bold.layout;
    final data = packMessage(const TextMessage('groove'), layout)!;
    final coded = layout.ldpc.encode(data);
    final beliefs = Float32List.fromList([for (final bit in coded) bit == 1 ? -2 : 2]);
    for (var i = 0; i < beliefs.length; i += 20) {
      beliefs[i] = -beliefs[i];
    }
    final message = unpackMessage(layout.ldpc.decode(beliefs)!, layout.infoBits);
    expect((message! as TextMessage).text, 'groove');
  });

  test('finds a wrong bit with the check sum', () {
    final layout = GrooveSize.bold.layout;
    final data = packMessage(const TextMessage('groove'), layout)!;
    data[40] ^= 1;
    expect(unpackMessage(data, layout.infoBits), isNull);
  });

  test('keeps the language and the packets of a voice', () {
    final text = GrooveMessage.fromBytes(0, const TextMessage('வணக்கம்', language: 'ta').toBytes())! as TextMessage;
    expect((text.text, text.language), ('வணக்கம்', 'ta'));
    final packets = [
      Uint8List.fromList([1, 2, 3]),
      Uint8List.fromList([4]),
    ];
    final voice = GrooveMessage.fromBytes(1, VoiceMessage(packets).toBytes())! as VoiceMessage;
    expect(voice.packets, packets);
    expect(voice.duration, const Duration(milliseconds: 120));
  });

  test('draws a sheet as a PDF file and as an SVG image', () {
    final sheet = GrooveSheet.single(_disc(GrooveSize.bold), 100, 'A (test) & more');
    final pdf = ascii.decode(sheet.toPdf());
    expect(pdf, startsWith('%PDF-1.4'));
    expect(pdf, contains('A  test  & more'));
    final table = int.parse(pdf.split('startxref\n').last.split('\n').first);
    expect(pdf.substring(table), startsWith('xref\n'));
    expect(sheet.toSvg(), contains('A (test) &amp; more'));
  });
}

GrooveDisc _disc(GrooveSize size) => GrooveDisc.encode(const TextMessage('The groove.', language: 'en'), size)!;

const _sums = ['cafca1ab', 'ec6e0735', '6fa1cf00', 'bef41773'];
