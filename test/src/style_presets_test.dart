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
  }

  test('all has each preset one time', () {
    expect(QrStylePresets.all.values.toSet(), hasLength(QrStylePresets.all.length));
    expect(QrStylePresets.all['classic'], same(QrStylePresets.classic));
  });
}
