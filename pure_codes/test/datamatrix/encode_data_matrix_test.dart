import 'package:pure_codes/pure_codes.dart';
import 'package:pure_codes/src/datamatrix/data_matrix_size.dart';
import 'package:pure_codes/src/datamatrix/data_matrix_text_encoder.dart';
import 'package:test/test.dart';

/// The code of the text 123456. The package `barcode` gives the same modules.
const _reference = [
  '#.#.#.#.#.',
  '##..#.##.#',
  '##.....#..',
  '##...###.#',
  '##....#...',
  '#.....####',
  '###.##....',
  '####.##..#',
  '#..###.#..',
  '##########',
];

DataMatrixSymbol _symbolOf(String text, {DataMatrixShape shape = .square, bool isGs1 = false}) =>
    encodeDataMatrix(text: text, shape: shape, isGs1: isGs1).valueOrNull!;

List<int> _wordsOf(String text, {bool isGs1 = false}) => dataMatrixWordsOf(text, isGs1: isGs1).all;

void main() {
  test('encodeDataMatrix draws the example of the standard', () {
    // ISO/IEC 16022 uses the text 123456 to explain each step.
    expect(_wordsOf('123456'), [142, 164, 186]);
    expect(kDataMatrixField.addParity([142, 164, 186], 5), [142, 164, 186, 114, 25, 5, 88, 102]);

    final code = _symbolOf('123456');
    expect(
      [
        for (var y = 0; y < code.rows; y++)
          [for (var x = 0; x < code.columns; x++) code.isDark(x: x, y: y) ? '#' : '.'].join(),
      ],
      _reference,
    );
  });

  test('each size has a different position for each bit', () {
    for (final size in kSquareSizes.followedBy(kRectangleSizes)) {
      final all = {...size.positions, ...size.fillers};
      expect(size.positions.length, 8 * (size.dataWords + size.parityWords), reason: '${size.rows}');
      expect(all.length, size.positions.length + size.fillers.length);
      expect(all.every((i) => size.patternAt(i % size.columns, i ~/ size.columns) == null), isTrue);
    }
  });

  test('the text encoder uses the mode with the fewest words', () {
    expect(_wordsOf('12'), [142]);
    expect(_wordsOf('ABCDEFGHIJKL').length, lessThanOrEqualTo(10));
    expect(_wordsOf('abcdefghijkl').length, lessThanOrEqualTo(10));
    expect(_wordsOf('é').take(2), [241, 27]);
    expect(_wordsOf('01', isGs1: true), [232, 131]);
  });

  test('encodeDataMatrix uses the smallest size of the shape', () {
    expect((_symbolOf('1').rows, _symbolOf('1').columns), (10, 10));
    expect((_symbolOf('1' * 3116).rows, _symbolOf('1' * 3116).columns), (144, 144));
    final wide = _symbolOf('1', shape: .rectangle);
    expect((wide.rows, wide.columns), (8, 18));
    // Six capitals in the set C40 need a word for the change and 4 words, and fill the code without a return to ASCII.
    expect(_symbolOf('ABCDEF').rows, 12);
  });

  test('encodeDataMatrix returns a failure for a text that it cannot use', () {
    CodeFailureReason? reasonOf(CodeResult<DataMatrixSymbol> result) =>
        result is CodeFailure<DataMatrixSymbol> ? result.reason : null;

    expect(reasonOf(encodeDataMatrix(text: '')), CodeFailureReason.unsupportedText);
    expect(reasonOf(encodeDataMatrix(text: '1' * 3117)), CodeFailureReason.textTooLong);
    expect(reasonOf(encodeDataMatrix(text: 'aB,' * 700)), CodeFailureReason.textTooLong);
    expect(reasonOf(encodeDataMatrix(text: '1' * 99, shape: .rectangle)), CodeFailureReason.textTooLong);
  });

  test('a symbol gives a bitmap, an image and SVG text', () {
    final code = _symbolOf('A');

    expect((code.toBitmap().width, code.toBitmap(border: 0, scale: 3).width), (12, 30));
    expect(code.toImage(border: 0, scale: 2).width, 20);
    expect(code.toSvg(), startsWith('<svg'));
    expect(code.isDark(x: -1, y: 0), isFalse);
  });
}
