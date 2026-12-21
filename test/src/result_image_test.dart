import 'package:pure_qr/pure_qr.dart';
import 'package:test/test.dart';

import 'test_utils.dart';

/// The side of the code and the width of its border, in modules, and the side of a module in pixels.
const _size = 21;
const _border = 4;
const _scale = 2;

void main() {
  final image = imageOfBitmap(
    encodeCode(
      text: 'HELLO WORLD',
      opts: const QrOpts(version: 1, ecc: .medium, border: _border, scale: _scale),
    ),
  );

  QrResultImage decodeWith(QrResultImageOptions options) =>
      decodeFirst(image, options: QrDecodeOptions(resultImage: options)).resultImage!;

  test('the default options give no image', () {
    expect(decodeFirst(image).resultImage, isNull);
  });

  test('the mode full gives the pixels of the input', () {
    final result = decodeWith(const .new(mode: .full, format: .grayscale));

    expect((result.width, result.height), (image.width, image.height));
    expect(result.data, image.data);
  });

  test('the mode crop gives the code with its padding', () {
    final result = decodeWith(const .new(mode: .crop, padding: 2));

    expect(result.mode, QrResultImageMode.crop);
    expect(result.width, closeTo(_size * _scale + 2 * 2, 4));
    expect([result.sourceRect.left, result.sourceRect.top], everyElement(lessThanOrEqualTo(_border * _scale)));
  });

  test('the mode normalized gives one pixel for each module', () {
    final result = decodeWith(const .new(mode: .normalized, format: .grayscale));

    expect((result.width, result.height), (_size, _size));
  });

  test('the mode modules gives 1 for a dark module', () {
    final result = decodeWith(const .new(mode: .modules, format: .binary));

    expect((result.width, result.height, result.format), (_size, _size, QrResultImageFormat.binary));
    // The first row starts with the 7 dark modules of the finder pattern and a light separator.
    expect(result.data.take(8), [1, 1, 1, 1, 1, 1, 1, 0]);
  });

  test('the maximum dimension limits the two sides', () {
    final result = decodeWith(const .new(mode: .full, maxDimension: 20));

    expect([result.width, result.height], everyElement(lessThanOrEqualTo(20)));
  });

  test('an RGB input can give an RGBA image', () {
    final rgb = imageOfBitmap(
      encodeCode(text: 'RGB TEST', opts: const QrOpts(scale: 2)),
      format: .rgb,
    );
    const options = QrDecodeOptions(
      resultImage: QrResultImageOptions(mode: .full, format: .rgba),
    );

    final result = decodeFirst(rgb, options: options).resultImage!;

    expect((result.format, result.pixelStride), (QrResultImageFormat.rgba, 4));
    expect(result.data, hasLength(rgb.width * rgb.height * 4));
  });

  test('decodeMulti gives each result an image', () {
    const options = QrDecodeOptions(resultImage: QrResultImageOptions(mode: .full));

    expect(decodeAll(image, options: options).single.resultImage, isNotNull);
  });

  test('the description of a result says that it has an image', () {
    const options = QrDecodeOptions(resultImage: QrResultImageOptions(mode: .full));

    expect('${decodeFirst(image, options: options)}', contains('resultImage: present'));
  });

  test('the description of a result says that it has no image', () {
    expect('${decodeFirst(image)}', contains('resultImage: null'));
  });

  test('the description of a rectangle has its position and its size', () {
    const rect = QrRect(left: 1, top: 2, width: 3, height: 4);

    expect('$rect', 'QrRect(left: 1, top: 2, width: 3, height: 4)');
  });

  const List<(QrResultImageMode, QrResultImageFormat)> unsupported = [
    (.crop, .binary),
    (.normalized, .source),
    (.modules, .rgba),
  ];
  for (final (mode, format) in unsupported) {
    test('the mode ${mode.name} does not support the format ${format.name}', () {
      expect(QrResultImageOptions(mode: mode, format: format).problem, contains('does not support'));
    });
  }

  test('a negative padding is a problem', () {
    expect(const QrResultImageOptions(padding: -1).problem, contains('padding'));
  });

  test('a maximum dimension of 0 is a problem', () {
    expect(const QrResultImageOptions(maxDimension: 0).problem, contains('maxDimension'));
  });

  test('valid options have no problem', () {
    expect(const QrResultImageOptions(mode: .crop, padding: 2, maxDimension: 10).problem, isNull);
  });
}
