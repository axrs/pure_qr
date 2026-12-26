import 'package:pure_codes/src/code_format.dart';
import 'package:pure_codes/src/core/image_point.dart';
import 'package:pure_codes/src/scanned_code.dart';

/// A PDF417 that a decoder read.
final class Pdf417Result implements ScannedCode {
  /// Creates a result.
  const Pdf417Result({
    required this.text,
    required this.corners,
    required this.rows,
    required this.columns,
    required this.errorLevel,
    required this.repairedWords,
  });

  /// The kind of code, which is always [MatrixFormat.pdf417].
  @override
  MatrixFormat get format => .pdf417;

  /// The text of the code.
  @override
  final String text;

  /// The corners of the code in the image: top left, top right, bottom right and bottom left of the upright code.
  @override
  final List<ImagePoint> corners;

  /// The number of rows.
  final int rows;

  /// The number of code words with data in a row.
  final int columns;

  /// The level of the error correction, from 0 to 8.
  final int errorLevel;

  /// The number of code words that the error correction repaired.
  final int repairedWords;

  @override
  String toString() => 'Pdf417Result($text, rows: $rows, columns: $columns, level: $errorLevel)';
}
