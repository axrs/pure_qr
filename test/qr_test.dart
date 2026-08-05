import 'package:dart_pmqr/dart_pmqr.dart';
import 'package:test/test.dart';

void main() {
  group('encodeQR', () {
    test('Version 1 Level L for "hello"', () {
      final bitmap = encodeQR(
        text: 'hello',
        opts: QrOpts(
          version: 1,
          ecc: ErrorCorrection.low,
          mask: 0,
        ),
      );

      // Verify dimensions: Ver 1 is 21x21, plus default border 2 on each side = 25x25
      expect(bitmap.width, 25);
      expect(bitmap.height, 25);

      final expectedAscii =
          '█████████████████████████\n'
          '██ ▄▄▄▄▄ ██ ▀ ▄█ ▄▄▄▄▄ ██\n'
          '██ █   █ █▄ █ ▄█ █   █ ██\n'
          '██ █▄▄▄█ ███▄█ █ █▄▄▄█ ██\n'
          '██▄▄▄▄▄▄▄█ ▀▄▀ █▄▄▄▄▄▄▄██\n'
          '██▄  ▀  ▄   ▄▄█▄ ███▄▀▀██\n'
          '███▄  ▄▄▄█▄███▄█▀█▄▄▄ ▄██\n'
          '██████▄█▄▄▀ ▄▀▄▀▄▀▄█▀▀▀██\n'
          '██ ▄▄▄▄▄ █    ▀ ▄ ▀█▄▄▄██\n'
          '██ █   █ █▄▄ ▄█▄  ██▀ ▄██\n'
          '██ █▄▄▄█ █  ▄█▄█▀█ █▄▀▄██\n'
          '██▄▄▄▄▄▄▄█▄█▄█▄█▄▄███▄▄██\n'
          '█████████████████████████\n';

      expect(bitmap.toASCII(), equals(expectedAscii));

      // Check some fixed modules
      // Finder pattern at top-left (after border 2)
      // The finder pattern itself is 7x7
      expect(bitmap.get(x: 2, y: 2), true);
      expect(bitmap.get(x: 8, y: 8), true);
      expect(bitmap.get(x: 2, y: 8), true);
      expect(bitmap.get(x: 8, y: 2), true);
      expect(bitmap.get(x: 5, y: 5), true);
      
      // White separator
      expect(bitmap.get(x: 9, y: 2), false);
      expect(bitmap.get(x: 2, y: 9), false);
    });

    test('Auto-version picking', () {
      final bitmap = encodeQR(text: 'This is a longer message that should require a larger version than 1.');
      // Size should be greater than 25x25 (Ver 1)
      expect(bitmap.width, greaterThan(25));
    });

    test('Different encoding modes', () {
      final numeric = encodeQR(text: '1234567890');
      final alpha = encodeQR(text: 'ABC 123');
      final byte = encodeQR(text: 'hello world!');
      
      expect(numeric.width, 25); // Should fit in Ver 1
      expect(alpha.width, 25); // Should fit in Ver 1
      expect(byte.width, 25); // Should fit in Ver 1
    });
  });
}
