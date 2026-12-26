import 'package:pure_codes/src/pdf417/pdf417_table.dart';

/// The largest number of columns with data.
const kPdf417MaxColumns = 30;

/// The smallest number of rows.
const kPdf417MinRows = 3;

/// The largest number of rows.
const kPdf417MaxRows = 90;

/// The largest number of code words, with those for the error correction.
const kPdf417MaxWords = 928;

/// The size of a code: the `columns` with data, the `rows`, and the `level` of the error correction from 0 to 8.
typedef Pdf417Layout = ({int columns, int rows, int level});

/// Returns the number of code words for the error correction.
int parityCountOf(int level) => 2 << level;

/// Returns the number of modules in a row: the start, two words with the size, the data, and the end.
int widthOf(int columns) => kPdf417Modules * (columns + 4) + 1;

/// Returns the word at the left or at the right of the data in [row]. It has the number of the row and a part of the size.
int sideWordOf(Pdf417Layout layout, int row, {required bool isLeft}) {
  final (:columns, :rows, :level) = layout;
  final parts = [(rows - 1) ~/ 3, 3 * level + (rows - 1) % 3, columns - 1];
  return 30 * (row ~/ 3) + parts[(row + (isLeft ? 0 : 2)) % 3];
}
