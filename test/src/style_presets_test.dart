import 'package:pure_qr/pure_qr.dart';
import 'package:test/test.dart';

import 'test_utils.dart';

void main() {
  final symbols = [
    successOf(
      encodeQR(
        text: 'https://example.com',
        opts: const QrOpts(ecc: .low),
      ),
    ),
    successOf(
      encodeQR(
        text: 'https://example.com/presets/${'x' * 120}',
        opts: const QrOpts(ecc: .medium),
      ),
    ),
  ];

  for (final MapEntry(key: name, value: style) in QrStylePresets.all.entries) {
    test('the $name preset has no problem, and the decoder reads it', () {
      for (final symbol in symbols) {
        expect(QrStyleCheck.of(symbol, style), isEmpty, reason: 'version ${symbol.version}');
      }
    });

    test('the decoder reads the $name preset with each size from 2 to 12 pixels for each module, in steps of 0.5', () {
      final symbol = symbols.first;
      const text = 'https://example.com';
      final side = symbol.size + 2 * style.quietZone;
      for (var halves = 4; halves <= 24; halves++) {
        final image = successOf(QrRaster.render(symbol, style: style, size: (halves * side / 2).round()));

        expect(successOf(QrDecoder.decode(image)).map((r) => r.text), [text], reason: '${halves / 2} pixels');
      }
    });
  }

  for (final MapEntry(key: name, value: style) in QrStylePresets.themed.entries) {
    test('the $name preset has no problem with short and long texts', () {
      for (final text in ['HI', 'https://dit-dah.app', 'https://example.com/${'x' * 200}']) {
        final symbol = successOf(style.encode(text: text));

        expect(QrStyleCheck.of(symbol, style), isEmpty, reason: 'version ${symbol.version}');
      }
    });

    test('the decoder reads the $name preset with each size from 2 to 12 pixels for each module, in steps of 0.5', () {
      const text = 'https://dit-dah.app';
      final symbol = successOf(style.encode(text: text));
      final side = symbol.size + 2 * style.quietZone;
      for (var halves = 4; halves <= 24; halves++) {
        final image = successOf(QrRaster.render(symbol, style: style, size: (halves * side / 2).round()));

        expect(successOf(QrDecoder.decode(image)).map((r) => r.text), [text], reason: '${halves / 2} pixels');
      }
    });
  }

  test('all has each preset one time', () {
    expect(QrStylePresets.all.values.toSet(), hasLength(QrStylePresets.all.length));
    expect(QrStylePresets.all['classic'], same(QrStylePresets.classic));
  });
}
