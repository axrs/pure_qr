import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_qr/pure_qr.dart';
import 'package:pure_qr/src/compact/compact_version.dart';
import 'package:test/test.dart';

import '../test_utils.dart';
import 'compact_vectors.dart';

/// Returns an image of [size] x [size] pixels. The function [isDark] gives the color of a pixel.
QrImage _imageOf(int size, bool Function(int x, int y) isDark) => QrImage(
  width: size,
  height: size,
  data: Uint8List.fromList([
    for (var y = 0; y < size; y++)
      for (var x = 0; x < size; x++) isDark(x, y) ? 20 : 235,
  ]),
  format: .grayscale,
);

/// Returns an image of [code], turned by [degrees] around its center.
QrImage _photoOf(
  Bitmap code, {
  double degrees = 0,
  double scale = 4,
  bool isMirrored = false,
  bool isNegative = false,
}) {
  final size = (math.max(code.width, code.height) * scale * 1.5).ceil() + 40;
  final angle = degrees * math.pi / 180;
  final (cos, sin) = (math.cos(angle), math.sin(angle));
  return _imageOf(size, (x, y) {
    final (dx, dy) = ((x + 0.5 - size / 2) / scale, (y + 0.5 - size / 2) / scale);
    final u = ((isMirrored ? -1 : 1) * (dx * cos + dy * sin) + code.width / 2).floor();
    final v = (dy * cos - dx * sin + code.height / 2).floor();
    final isInside = u >= 0 && v >= 0 && u < code.width && v < code.height;
    return (isInside && code.get(x: u, y: v)) != isNegative;
  });
}

List<CompactQrResult> _read(QrImage image, {Set<CompactQrFormat> formats = const {.micro, .rectangular}}) =>
    successOf(CompactQrDecoder.decode(image, formats: formats));

String? _textOf(CompactQrSymbol code, {double degrees = 0}) =>
    _read(_photoOf(code.toBitmap(), degrees: degrees)).singleOrNull?.text;

Bitmap _vector(String rows) => bitmapOf([
  for (final row in rows.split('\n')) [for (final module in row.split('')) module == '1'],
]).border(size: 2, v: false);

void main() {
  test('reads the codes of another generator', () {
    for (final (rows, text, name) in [
      (kMicro1, '12345', 'M1'),
      (kMicro2, '01234567', 'M2'),
      (kMicro3, '12345678901234567890123', 'M3'),
      (kMicro4, '12345678901234567890123456789012345', 'M4'),
      (kR13x77, String.fromCharCodes([for (var i = 1; i < 28; i++) i]), 'R13x77'),
    ]) {
      final result = _read(_photoOf(_vector(rows))).single;
      expect((result.text, result.name), (text, name));
    }
  });

  test('reads each size and each level', () {
    for (final (index, version) in kMicroVersions.indexed) {
      for (final ecc in version.levels.keys) {
        expect(_textOf(successOf(encodeMicroQr(text: '407', version: index + 1, ecc: ecc))), '407');
      }
    }
    for (final CompactVersion(:width, :height, :levels) in kRectangularVersions) {
      for (final ecc in levels.keys) {
        final code = successOf(encodeRmqr(text: 'A7', ecc: ecc, height: height, width: width));
        expect(_textOf(code), 'A7', reason: '${code.name} $ecc');
      }
    }
  });

  test('reads digits, capitals and bytes', () {
    for (final text in ['0012', 'LOT-47:B', 'abc', 'é€']) {
      expect(_textOf(successOf(encodeMicroQr(text: text))), text);
      expect(_textOf(successOf(encodeRmqr(text: text))), text);
    }
  });

  test('reads a code at each angle, in a mirror, and as a negative', () {
    final micro = successOf(encodeMicroQr(text: 'Turn 1')).toBitmap();
    final long = successOf(encodeRmqr(text: 'https://example.com')).toBitmap();
    for (final (code, text) in [(micro, 'Turn 1'), (long, 'https://example.com')]) {
      for (var degrees = 0.0; degrees < 360; degrees += 40) {
        expect(_read(_photoOf(code, degrees: degrees)).single.text, text, reason: '$degrees');
      }
      expect(_read(_photoOf(code, isMirrored: true)).single.text, text);
      expect(_read(_photoOf(code, isNegative: true)).single.text, text);
    }
  });

  test('gives the corners and the size', () {
    final code = successOf(encodeRmqr(text: 'corner', height: 11, width: 43));
    final result = _read(_photoOf(code.toBitmap(border: 0), scale: 5)).single;
    expect(
      (result.width, result.height, result.name, result.format, result.ecc),
      (43, 11, 'R11x43', CompactQrFormat.rectangular, code.ecc),
    );
    // The image has 363 pixels on a side, and the code is in the middle.
    final expected = [(74.0, 154.0), (289.0, 154.0), (289.0, 209.0), (74.0, 209.0)];
    for (final (i, corner) in result.corners.indexed) {
      expect(corner.x, closeTo(expected[i].$1, 1));
      expect(corner.y, closeTo(expected[i].$2, 1));
    }
    expect('$result', 'CompactQrResult(corner, R11x43, ecc: ${code.ecc?.name})');
  });

  test('repairs damage, but does not guess', () {
    final code = successOf(encodeMicroQr(text: 'repair', version: 4, ecc: .quartile)).toBitmap();
    Bitmap damaged(int size) =>
        _copyOf(code)..rectV(c: (x: 19 - size, y: 19 - size), size: (width: size, height: size), v: true);
    expect(_read(_photoOf(damaged(3))).single.text, 'repair');
    expect(_read(_photoOf(damaged(8))), isEmpty);
  });

  group('with more than one code', () {
    final micro = successOf(encodeMicroQr(text: 'one')).toBitmap(scale: 4);
    final long = successOf(encodeRmqr(text: 'two')).toBitmap(scale: 4);
    final image = _imageOf(320, (x, y) => _isDark(micro, x - 20, y - 20) || _isDark(long, x - 60, y - 200));

    test('reads all the codes, or only the first', () {
      expect(_read(image).map((code) => code.text), unorderedEquals(['one', 'two']));
      expect(successOf(CompactQrDecoder.decode(image, stopAtFirst: true)), hasLength(1));
    });

    test('reads only the kinds that the caller selects', () {
      expect(_read(image, formats: {.micro}).single.text, 'one');
      expect(_read(image, formats: {.rectangular}).single.text, 'two');
      expect(_read(image, formats: {}), isEmpty);
    });
  });

  test('does not read a QR code, and QrDecoder does not read these codes', () {
    expect(_read(_photoOf(encodeCode(text: 'https://example.com'))), isEmpty);
    expect(decodeAll(_photoOf(successOf(encodeMicroQr(text: '12')).toBitmap())), isEmpty);
    expect(decodeAll(_photoOf(successOf(encodeRmqr(text: '12')).toBitmap())), isEmpty);
  });

  test('fails for an image that is not valid', () {
    final image = QrImage(width: 100, height: 100, data: Uint8List(10), format: .grayscale);
    expect(CompactQrDecoder.decode(image), isA<QrFailure<List<CompactQrResult>>>());
  });
}

bool _isDark(Bitmap code, int x, int y) =>
    x >= 0 && y >= 0 && x < code.width && y < code.height && code.get(x: x, y: y);

Bitmap _copyOf(Bitmap code) => code.border(size: 0, v: false);
