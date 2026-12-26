import 'dart:typed_data';

import 'package:pure_qr/pure_qr.dart';
import 'package:pure_qr/src/binarizer.dart';
import 'package:test/test.dart';

import 'test_utils.dart';

/// Returns a square image. Its left half is light and its right half is dark.
QrImage _halfDark(int side, {ImageFormat format = .grayscale}) =>
    imageOf((x, _) => x < side ~/ 2 ? 200 : 50, width: side, height: side, format: format);

void main() {
  for (final format in ImageFormat.values) {
    test('toBitmap makes the dark half of a ${format.name} image dark', () {
      final bitmap = Binarizer.toBitmap(_halfDark(40, format: format));

      expect(bitmap.get(x: 5, y: 5), isFalse);
      expect(bitmap.get(x: 35, y: 5), isTrue);
    });
  }

  // The blocks have a side of 8 pixels, so the last block of these images is not complete.
  for (final side in [41, 42, 47]) {
    test('toBitmap reads the last pixel of an image with a side of $side pixels', () {
      final bitmap = Binarizer.toBitmap(_halfDark(side));

      expect((bitmap.width, bitmap.height), (side, side));
      expect(bitmap.get(x: side - 1, y: side - 1), isTrue);
    });
  }

  test('toBitmap reads RGBA pixels that do not start at a multiple of 4 bytes', () {
    final aligned = _halfDark(40, format: .rgba);
    final buffer = Uint8List(aligned.data.length + 1)..setAll(1, aligned.data);
    final image = QrImage(width: 40, height: 40, data: .sublistView(buffer, 1), format: .rgba);

    expect('${Binarizer.toBitmap(image)}', '${Binarizer.toBitmap(aligned)}');
  });

  test('toBitmap makes an image with one color light', () {
    final image = imageOf((_, _) => 128, width: 80, height: 80);

    expect(Binarizer.toBitmap(image).popcnt(), 0);
  });

  test('toBitmap ignores a difference in brightness of 10', () {
    final image = imageOf((x, _) => x % 10 < 7 ? 50 : 60, width: 80, height: 80);

    expect(Binarizer.toBitmap(image).popcnt(), 0);
  });

  test('toBitmap gives the same result for noise on each platform', () {
    var random = 2;
    final image = imageOf(
      (x, _) {
        random = (random * 1103 + 12345) % 65536;
        return (random >> 8) ~/ 3 + x ~/ 16;
      },
      width: 400,
      height: 300,
    );

    // The number of dark pixels on the VM. `dart test -p node` runs this test on the web.
    expect(Binarizer.toBitmap(image).popcnt(), 59255);
  });

  test('the decoder does not binarize an image with a side of less than 40 pixels', () {
    final result = QrDecoder.decode(_halfDark(39));

    expect(
      result,
      isA<QrFailure<List<QrDecodeResult>>>().having((it) => it.reason, 'reason', QrFailureReason.imageTooSmall),
    );
  });

  group('a state', () {
    late QrDecoderState state;

    setUp(() => state = QrDecoderState());

    test('keeps its buffers for an image of the same size', () {
      final bitmap = Binarizer.toBitmap(_halfDark(40), state: state);
      final brightness = state.instanceBrightness;

      expect(Binarizer.toBitmap(_halfDark(40), state: state), same(bitmap));
      expect(state.instanceBrightness, same(brightness));
    });

    test('gets a larger buffer for a larger image', () {
      Binarizer.toBitmap(_halfDark(40), state: state);
      Binarizer.toBitmap(_halfDark(80), state: state);

      expect(state.instanceBrightness.length, greaterThanOrEqualTo(80 * 80));
    });
  });
}
