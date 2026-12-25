import 'package:pure_codes/src/core/bitmap.dart';
import 'package:pure_codes/src/core/result.dart';
import 'package:pure_codes/src/datamatrix/data_matrix_size.dart';
import 'package:pure_codes/src/datamatrix/data_matrix_symbol.dart';
import 'package:pure_codes/src/datamatrix/data_matrix_text_encoder.dart';

/// The largest number of characters: two digits for each word of the largest code.
const _maxLength = 3116;

/// The shape of a Data Matrix.
enum DataMatrixShape {
  /// A square with 10 to 144 modules on a side.
  square,

  /// A rectangle with 8 x 18 to 16 x 48 modules. It has space for 98 digits or less.
  rectangle,
}

/// Encodes [text] into a Data Matrix of the smallest possible size.
///
/// A text that is not only ASCII is in UTF-8, and the code says so.
///
/// If [isGs1] is `true`, the code says that the text is GS1 data, as on a package of medicine. Write the application
/// identifiers without brackets. After an element with a variable length, write the character `\u001D`. The function does
/// not examine the identifiers.
///
/// The result can be a [CodeFailure]:
///
/// - [CodeFailureReason.textTooLong]: the text does not fit in the largest code of this [shape].
/// - [CodeFailureReason.unsupportedText]: the text is empty.
CodeResult<DataMatrixSymbol> encodeDataMatrix({
  required String text,
  DataMatrixShape shape = .square,
  bool isGs1 = false,
}) {
  if (text.isEmpty) return const CodeFailure(.unsupportedText, 'the text is empty');
  final words = text.length > _maxLength ? null : dataMatrixWordsOf(text, isGs1: isGs1);
  for (final size in shape == .square ? kSquareSizes : kRectangleSizes) {
    // At the end of a full code, the return to ASCII is not necessary.
    if (words == null || words.necessary > size.dataWords) continue;
    return CodeSuccess(_symbolOf(size, fillWords(words.all, size.dataWords)));
  }
  return const CodeFailure(.textTooLong, 'the text does not fit in the largest code');
}

DataMatrixSymbol _symbolOf(DataMatrixSize size, List<int> data) {
  final words = [...data, ..._parityOf(size, data)];
  final code = Bitmap(width: size.columns, height: size.rows)
    ..rectFn(
      c: (x: 0, y: 0),
      size: (width: size.columns, height: size.rows),
      fn: (p, _) => size.patternAt(p.x, p.y) ?? false,
    );
  void draw(int position, {required bool isDark}) =>
      code.set(x: position % size.columns, y: position ~/ size.columns, v: isDark);
  for (final (i, position) in size.positions.indexed) {
    draw(position, isDark: (words[i ~/ 8] >> (7 - i % 8)).isOdd);
  }
  for (final position in size.fillers) {
    draw(position, isDark: true);
  }
  return DataMatrixSymbol(code);
}

/// Returns the words for the error correction. The words of the blocks alternate.
List<int> _parityOf(DataMatrixSize size, List<int> data) {
  final DataMatrixSize(:blocks, :parityWords) = size;
  final count = parityWords ~/ blocks;
  final parity = List.filled(parityWords, 0);
  for (var block = 0; block < blocks; block++) {
    final own = [for (var i = block; i < data.length; i += blocks) data[i]];
    final first = (block - data.length) % blocks;
    for (final (i, word) in kDataMatrixField.addParity(own, count).skip(own.length).indexed) {
      parity[first + i * blocks] = word;
    }
  }
  return parity;
}
