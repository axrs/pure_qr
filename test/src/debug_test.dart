import 'dart:async';

import 'package:pure_qr/pure_qr.dart';
import 'package:test/test.dart';

import 'test_utils.dart';

/// Runs [body] and returns the lines that it prints.
List<String> _printsOf(void Function() body) {
  final lines = <String>[];
  runZoned(body, zoneSpecification: ZoneSpecification(print: (_, _, _, line) => lines.add(line)));
  return lines;
}

void main() {
  setUp(() => qrDebugEnabled = true);
  tearDown(() => qrDebugEnabled = false);

  test('encodeQR prints its steps', () {
    expect(_printsOf(() => encodeCode(text: 'HELLO')), contains(contains('[QR] encodeBytes')));
  });

  test('decode prints its steps', () {
    final image = imageOfCodes(['HELLO']);

    expect(
      _printsOf(() => QrDecoder.decode(image, options: const QrDecodeOptions(stopAtFirst: true))),
      containsAll([contains('[QR] QrDecoder.decode'), contains('[QR] Binarizer.toBitmap')]),
    );
  });

  test('encodeQR prints nothing if the flag is off', () {
    qrDebugEnabled = false;

    expect(_printsOf(() => encodeCode(text: 'HELLO')), isEmpty);
  });

  test('qrLogVerbose writes to the developer log and does not print', () {
    expect(_printsOf(() => qrLogVerbose('a message')), isEmpty);
  });
}
