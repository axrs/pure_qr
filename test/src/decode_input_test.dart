import 'dart:math';
import 'dart:typed_data';

import 'package:pure_qr/pure_qr.dart';
import 'package:pure_qr/src/painter.dart';
import 'package:pure_qr/src/rs.dart';
import 'package:test/test.dart';

import 'test_utils.dart';

const _text = 'HELLO WORLD';

/// Returns the pixels of the codes of [texts], which are next to each other. A part of the pixels, [noise], is wrong.
QrImage _imageOf(
  ImageFormat format, {
  List<String> texts = const [_text],
  int extraBytes = 0,
  int offset = 0,
  double noise = 0,
}) {
  final random = Random(1);
  final codes = [for (final text in texts) encodeCode(text: text, opts: const QrOpts(version: 1), scale: 4, border: 4)];
  final side = codes.first.width;
  final stride = format == .grayscale ? 1 : 4;
  final bytes = [
    for (var y = 0; y < side; y++)
      for (final code in codes)
        for (var x = 0; x < side; x++)
          ...List.filled(stride, code.get(x: x, y: y) == random.nextDouble() >= noise ? 0 : 255),
  ];
  final buffer = Uint8List(offset + bytes.length + extraBytes)..setAll(offset, bytes);
  return QrImage(width: side * codes.length, height: side, data: .sublistView(buffer, offset), format: format);
}

void main() {
  test('a decode ignores the bytes after a grayscale image', () {
    expect(decodeFirst(_imageOf(.grayscale, extraBytes: 100)).text, _text);
  });

  test('a decode ignores the bytes after an RGBA image that is not aligned', () {
    expect(decodeFirst(_imageOf(.rgba, extraBytes: 100, offset: 1)).text, _text);
  });

  test('decode with a state reads two codes with noise as it does without a state', () {
    final image = _imageOf(.grayscale, texts: ['FIRST', 'SECOND'], noise: 0.06);

    final results = decodeAll(image);

    expect(results.map((result) => result.text), unorderedEquals(['FIRST', 'SECOND']));
    expect('${decodeAll(image, state: QrDecoderState())}', '$results');
  });

  test('a value that is not in the alphanumeric alphabet makes the decode fail', () {
    // The mode 0010, the count 000000010, and the value 11111111111.
    final data = Uint8List.fromList([0x20, 0x17, 0xFF, for (var i = 0; i < 13; i++) 0]);
    final words = Uint8List.fromList([...data, ...const Rs(eccWords: 10).encode(data)]);
    final code = drawQR(version: 1, ecc: .medium, data: words, maskIdx: 0);

    expect(QrDecoder.decodeBitmap(code), isA<QrFailure<QrCodeContent>>());
  });
}
