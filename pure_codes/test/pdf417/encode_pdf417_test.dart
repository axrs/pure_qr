import 'package:pure_codes/pure_codes.dart';
import 'package:pure_codes/src/pdf417/pdf417_table.dart';
import 'package:pure_codes/src/pdf417/pdf417_text_decoder.dart';
import 'package:pure_codes/src/pdf417/pdf417_text_encoder.dart';
import 'package:test/test.dart';

CodeFailureReason? _failureOf(CodeResult<Pdf417Symbol> result) => switch (result) {
  CodeFailure(:final reason) => reason,
  CodeSuccess() => null,
};

void main() {
  test('the table has 929 different words of 17 modules for each group', () {
    final keys = <String>{};
    for (final (group, words) in kPdf417Widths.indexed) {
      expect(words, hasLength(929));
      for (final widths in words) {
        expect(widths, hasLength(8));
        expect(widths.reduce((a, b) => a + b), 17);
        // The standard calculates the number of the group from the widths of the bars.
        expect((widths[0] - widths[2] + widths[4] - widths[6]) % 9, 3 * group);
        keys.add('$widths');
      }
    }
    expect(keys, hasLength(3 * 929));
  });

  group('the words of a text:', () {
    for (final (name, text, words) in [
      ('characters, as in the standard', 'PDF417', [453, 178, 121, 239]),
      ('digits, as in the standard', '000213298174000', [902, 1, 624, 434, 632, 282, 200]),
      ('one byte for each word', '\x01\x02', [901, 1, 2]),
      ('UTF-8', 'é', [927, 26, 901, 195, 169]),
    ]) {
      test(name, () {
        expect(pdf417WordsOf(text), words);
        expect(pdf417TextOf(words), text);
      });
    }
  });

  test('the decoder reads the words of other encoders', () {
    // 6 bytes in 5 words, from the standard.
    expect(pdf417TextOf([924, 163, 238, 432, 766, 244]), 'alcool');
    // One byte in a text.
    expect(pdf417TextOf([1, 913, 65, 1]), 'ABAAB');
    // A group of codes: the text is before the information.
    expect(pdf417TextOf([1, 928, 111, 100]), 'AB');
    expect(pdf417TextOf([902]), isNot(isNull));
    expect(pdf417TextOf([901, 899]), isNull);
    expect(pdf417TextOf([927]), isNull);
    expect(pdf417TextOf([905]), isNull);
  });

  test('the symbol has the start and the end in each row', () {
    final code = encodePdf417(text: 'PDF417', columns: 2, errorLevel: 1).valueOrNull!;

    // The number, 4 words and 4 words for the error correction need 5 rows of 2.
    expect((code.columns, code.rows, code.errorLevel, code.width), (2, 5, 1, 103));
    for (final widths in code.widths) {
      expect(widths.take(8), kPdf417Start);
      expect(widths.skip(widths.length - 9), kPdf417Stop);
      expect(widths.reduce((a, b) => a + b), code.width);
    }
  });

  test('the images have the quiet zone and the height of the rows', () {
    final code = encodePdf417(text: 'PDF417', columns: 2, errorLevel: 1).valueOrNull!;
    final bitmap = code.toBitmap();
    final image = code.toImage(rowHeight: 4, border: 3, scale: 2);

    expect((bitmap.width, bitmap.height), (107, 19));
    expect((bitmap.get(x: 1, y: 5), bitmap.get(x: 2, y: 2), bitmap.get(x: 2, y: 1)), (false, true, false));
    expect((image.width, image.height), (2 * 109, 2 * 26));
    expect(code.toSvg(), contains('viewBox="0 0 107 19"'));
  });

  test('the options stay in their limits', () {
    final code = encodePdf417(text: 'abc', columns: 99, errorLevel: 12).valueOrNull!;
    final small = encodePdf417(text: 'abc', columns: -1, errorLevel: -1).valueOrNull!;

    expect((code.columns, code.errorLevel), (30, 8));
    expect((small.columns, small.errorLevel), (1, 0));
  });

  test('a text that is not possible gives a failure', () {
    expect(_failureOf(encodePdf417(text: '')), CodeFailureReason.unsupportedText);
    expect(_failureOf(encodePdf417(text: '1' * 2711)), CodeFailureReason.textTooLong);
    expect(_failureOf(encodePdf417(text: 'a' * 2000)), CodeFailureReason.textTooLong);
    expect(_failureOf(encodePdf417(text: 'a' * 300, columns: 1)), CodeFailureReason.textTooLong);
    expect(encodePdf417(text: '1' * 2710, errorLevel: 0).valueOrNull, isNotNull);
  });
}
