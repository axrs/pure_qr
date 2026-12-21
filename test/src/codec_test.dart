import 'dart:typed_data';

import 'package:pure_qr/pure_qr.dart';
import 'package:test/test.dart';

import 'test_utils.dart';

/// The result that [_FakeCodec] gives for each image.
const _fakeResult = QrDecodeResult(
  text: 'fake',
  bounds: QrBounds(minX: 0, minY: 0, maxX: 1, maxY: 1),
  points: [],
  version: 1,
  size: 21,
  ecc: .low,
  mask: 0,
  moduleSize: 1,
);

/// A codec as a test of an app can have it.
class _FakeCodec implements QrCodec {
  @override
  QrResult<Bitmap> encode({required String text, QrOpts? opts}) => QrSuccess(Bitmap(width: 1, height: 1));

  @override
  QrResult<List<QrDecodeResult>> decode(
    QrImage image, {
    QrDecoderState? state,
    QrDecodeOptions options = const QrDecodeOptions(),
  }) => const QrSuccess([_fakeResult]);
}

void main() {
  const codec = QrCodec();
  final code = encodeCode(text: 'CODEC', opts: const QrOpts(scale: 4, border: 4));
  final image = imageOfBitmap(code);

  test('encode gives the same code as the function', () {
    final result = successOf(codec.encode(text: 'CODEC', opts: const QrOpts(scale: 4, border: 4)));

    expect(result.toString(), code.toString());
  });

  test('a test can replace encode with its own class', () {
    final QrCodec fake = _FakeCodec();

    expect(successOf(fake.encode(text: 'x')).width, 1);
  });

  test('decode reads the code', () {
    expect(decodeTexts(codec.decode(image)), ['CODEC']);
  });

  test('decode gives the options to the decoder', () {
    const options = QrDecodeOptions(resultImage: QrResultImageOptions(mode: .crop));

    final results = successOf(codec.decode(image, options: options));

    expect(results.single.resultImage?.mode, QrResultImageMode.crop);
  });

  test('decode gives the failure of the decoder', () {
    final small = QrImage(width: 10, height: 10, data: Uint8List(100), format: .grayscale);

    expect(codec.decode(small), isA<QrFailure<List<QrDecodeResult>>>());
  });

  test('a test can replace the codec with its own class', () {
    final QrCodec fake = _FakeCodec();

    expect(decodeTexts(fake.decode(image)), ['fake']);
  });
}

/// Returns the texts of a decode that succeeded.
List<String> decodeTexts(QrResult<List<QrDecodeResult>> result) => [
  for (final code in successOf(result)) code.text,
];
