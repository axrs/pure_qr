import 'package:pure_codes/src/code_format.dart';
import 'package:pure_codes/src/core/image_point.dart';
import 'package:pure_codes/src/scanned_code.dart';

/// A Data Matrix that a decoder read.
final class DataMatrixResult implements ScannedCode {
  /// Creates a result.
  const DataMatrixResult({
    required this.text,
    required this.corners,
    required this.rows,
    required this.columns,
    required this.isGs1,
    required this.repairedWords,
    required this.isMirrored,
    required this.isInverted,
  });

  /// The kind of code, which is always [MatrixFormat.dataMatrix].
  @override
  MatrixFormat get format => .dataMatrix;

  /// The text of the code. In GS1 data, the character `\u001D` is after an element with a variable length.
  @override
  final String text;

  /// The corners of the code in the image: top left, top right, bottom right and bottom left of the upright code.
  ///
  /// The two dark lines of an upright code are on the left and at the bottom.
  @override
  final List<ImagePoint> corners;

  /// The number of modules in a column.
  final int rows;

  /// The number of modules in a row.
  final int columns;

  /// `true` if the code says that its text is GS1 data.
  final bool isGs1;

  /// The number of words that the error correction repaired.
  final int repairedWords;

  /// `true` if the image shows the code as in a mirror.
  final bool isMirrored;

  /// `true` if the code is light on a dark background.
  final bool isInverted;

  @override
  String toString() => 'DataMatrixResult($text, size: $rows x $columns)';
}
