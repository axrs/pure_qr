import 'package:pure_qr/pure_qr.dart';
import 'package:test/test.dart';

import 'src/test_utils.dart';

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
    final code = encodeCode(
      text: 'hello',
      opts: const QrOpts(version: 1, ecc: .low, mask: 0),
    );

    expect(code.toASCII(), _hello);
  });

  test('encodeQR adds a border of 2 modules', () {
    expect(encodeCode(text: 'hello', opts: const QrOpts(version: 1)).width, 21 + 2 * 2);
  });

  test('encodeQR uses a larger version for a longer text', () {
    final code = encodeCode(text: 'This is a longer message that should require a larger version than 1.');

    expect(code.width, greaterThan(21 + 2 * 2));
  });

  // With the level M, the version 1 has a place for 34 digits, 20 alphanumeric characters or 14 bytes.
  const longest = {'numeric': 34, 'alphanumeric': 20, 'byte': 14};
  const characters = {'numeric': '1', 'alphanumeric': 'A', 'byte': 'a'};
  for (final MapEntry(key: encoding, value: length) in longest.entries) {
    test('encodeQR puts $length $encoding characters in the version 1', () {
      final text = characters[encoding]! * length;

      expect(
        encodeCode(
          text: text,
          opts: const QrOpts(ecc: .medium, border: 0),
        ).width,
        21,
      );
      expect(
        encodeCode(
          text: '$text${characters[encoding]}',
          opts: const QrOpts(ecc: .medium, border: 0),
        ).width,
        25,
      );
    });
  }

  /// Matches a failure of `encodeQR` because of [reason].
  Matcher failsWith(QrFailureReason reason) =>
      isA<QrFailure<Bitmap>>().having((failure) => failure.reason, 'reason', reason);

  const invalid = {
    'a version of 0': QrOpts(version: 0),
    'a version of 41': QrOpts(version: 41),
    'a mask of 8': QrOpts(mask: 8),
    'a negative border': QrOpts(border: -1),
    'a scale of 0': QrOpts(scale: 0),
    'the kanji encoding': QrOpts(encoding: .kanji),
  };
  for (final MapEntry(key: name, value: opts) in invalid.entries) {
    test('encodeQR fails for $name', () {
      expect(encodeQR(text: '1', opts: opts), failsWith(.invalidOptions));
    });
  }

  test('encodeQR fails for a text that the selected encoding cannot hold', () {
    expect(
      encodeQR(
        text: 'abc',
        opts: const QrOpts(encoding: .numeric),
      ),
      failsWith(.unsupportedText),
    );
  });

  test('encodeQR fails for a text that is too long for the selected version', () {
    expect(encodeQR(text: 'a' * 15, opts: const QrOpts(version: 1)), failsWith(.textTooLong));
  });

  test('encodeQR fails for a text that is too long for every version', () {
    expect(encodeQR(text: 'a' * 3000), failsWith(.textTooLong));
  });
}
