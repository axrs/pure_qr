import 'package:pure_qr/pure_qr.dart';
import 'package:test/test.dart';

/// The code of "hello" with the version 1, the error correction level L and the mask 0.
const _hello =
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

void main() {
  test('encodeQR draws the modules of the QR standard', () {
    final code = encodeQR(
      text: 'hello',
      opts: const QrOpts(version: 1, ecc: .low, mask: 0),
    );

    expect(code.toASCII(), _hello);
  });

  test('encodeQR adds a border of 2 modules', () {
    expect(encodeQR(text: 'hello', opts: const QrOpts(version: 1)).width, 21 + 2 * 2);
  });

  test('encodeQR uses a larger version for a longer text', () {
    final code = encodeQR(text: 'This is a longer message that should require a larger version than 1.');

    expect(code.width, greaterThan(21 + 2 * 2));
  });

  // With the level M, the version 1 has a place for 34 digits, 20 alphanumeric characters or 14 bytes.
  const longest = {'numeric': 34, 'alphanumeric': 20, 'byte': 14};
  const characters = {'numeric': '1', 'alphanumeric': 'A', 'byte': 'a'};
  for (final MapEntry(key: encoding, value: length) in longest.entries) {
    test('encodeQR puts $length $encoding characters in the version 1', () {
      final text = characters[encoding]! * length;

      expect(
        encodeQR(
          text: text,
          opts: const QrOpts(ecc: .medium, border: 0),
        ).width,
        21,
      );
      expect(
        encodeQR(
          text: '$text${characters[encoding]}',
          opts: const QrOpts(ecc: .medium, border: 0),
        ).width,
        25,
      );
    });
  }
}
