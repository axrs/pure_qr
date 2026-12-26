import 'package:pure_codes/src/core/result.dart';
import 'package:pure_codes/src/pdf417/pdf417_layout.dart';
import 'package:pure_codes/src/pdf417/pdf417_symbol.dart';
import 'package:pure_codes/src/pdf417/pdf417_table.dart';
import 'package:pure_codes/src/pdf417/pdf417_text_encoder.dart';
import 'package:pure_codes/src/pdf417/pdf417_words.dart';
import 'package:pure_codes/src/pdf417/prime_field.dart';

/// The width of a code in comparison with its height, if the caller does not give the number of columns.
const _ratio = 3;

/// The height of a row in modules that the encoder uses to calculate the ratio.
const _rowHeight = 3;

/// The largest number of digits in a code. No text can be longer.
const _maxLength = 2710;

/// Encodes [text] into a PDF417, as on a driving licence or a boarding pass.
///
/// The [columns] are the number of code words in a row, from 1 to 30. Without this number, the code has a width of
/// approximately 3 times its height. The [errorLevel] is from 0 to 8, and each level has twice the words of the level
/// before it for the error correction. Without it, the level is the one that the standard recommends, from 2 to 5.
///
/// A text that is not only ASCII is in UTF-8, and the code says so.
///
/// The result can be a [CodeFailure]:
///
/// - [CodeFailureReason.textTooLong]: the text does not fit in a code with these options.
/// - [CodeFailureReason.unsupportedText]: the text is empty.
///
/// A value outside the limits becomes the nearest permitted value.
CodeResult<Pdf417Symbol> encodePdf417({required String text, int? columns, int? errorLevel}) {
  if (text.isEmpty) return const CodeFailure(.unsupportedText, 'the text is empty');
  const failure = CodeFailure<Pdf417Symbol>(.textTooLong, 'the text does not fit in a PDF417 of this size');
  if (text.length > _maxLength) return failure;
  final words = pdf417WordsOf(text);
  final level = errorLevel?.clamp(0, 8) ?? _levelFor(words.length);
  final layout = _layoutFor(words.length + 1 + parityCountOf(level), level: level, columns: columns);
  if (layout == null) return failure;
  return CodeSuccess(_symbolOf(layout, words));
}

int _levelFor(int words) => switch (words) {
  <= 40 => 2,
  <= 160 => 3,
  <= 320 => 4,
  _ => 5,
};

Pdf417Layout? _layoutFor(int words, {required int level, required int? columns}) {
  if (words > kPdf417MaxWords) return null;
  Pdf417Layout? best;
  var bestDifference = double.infinity;
  final (first, last) = (columns?.clamp(1, kPdf417MaxColumns) ?? 1, columns?.clamp(1, kPdf417MaxColumns) ?? 30);
  for (var count = first; count <= last; count++) {
    final rows = (words / count).ceil().clamp(kPdf417MinRows, 1 << 30);
    if (rows > kPdf417MaxRows || rows * count > kPdf417MaxWords) continue;
    final ratio = widthOf(count) / (rows * _rowHeight) / _ratio;
    final difference = ratio > 1 ? ratio : 1 / ratio;
    if (difference >= bestDifference) continue;
    (best, bestDifference) = ((columns: count, rows: rows, level: level), difference);
  }
  return best;
}

Pdf417Symbol _symbolOf(Pdf417Layout layout, List<int> words) {
  final (:columns, :rows, :level) = layout;
  final count = parityCountOf(level);
  final space = columns * rows - count;
  final data = [space, ...words, ...List.filled(space - words.length - 1, Pdf417Control.text)];
  final all = [...data, ...parityOf(data, count)];
  List<int> wordsOf(int row) => [
    sideWordOf(layout, row, isLeft: true),
    ...all.sublist(row * columns, (row + 1) * columns),
    sideWordOf(layout, row, isLeft: false),
  ];
  return Pdf417Symbol(
    columns: columns,
    errorLevel: level,
    widths: [
      for (var row = 0; row < rows; row++)
        [...kPdf417Start, for (final word in wordsOf(row)) ...kPdf417Widths[row % 3][word], ...kPdf417Stop],
    ],
  );
}
