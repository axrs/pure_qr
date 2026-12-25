import 'package:pure_codes/src/core/word_field.dart';
import 'package:pure_codes/src/datamatrix/word_placer.dart';

/// The field of the words of a Data Matrix.
final WordField kDataMatrixField = WordField(8, polynomial: 0x12D);

/// A size of a Data Matrix, from the standard ISO/IEC 16022.
///
/// A code has one or more regions. Each region has a dark line on the left and at the bottom. The modules at the
/// top and on the right have alternate colors.
final class DataMatrixSize {
  DataMatrixSize._(
    this.rows,
    this.columns, {
    required this.dataWords,
    required this.parityWords,
    int regions = 1,
    this.blocks = 1,
  }) : _regionRows = rows == columns ? rows ~/ regions : rows,
       _regionColumns = columns ~/ regions;

  /// The number of modules in a column of the code.
  final int rows;

  /// The number of modules in a row of the code.
  final int columns;

  /// The number of words for the text.
  final int dataWords;

  /// The number of words for the error correction.
  final int parityWords;

  /// The number of parts with their own error correction. The word `i` is in the part `i % blocks`.
  final int blocks;

  final int _regionRows;
  final int _regionColumns;

  /// `true` if the code is not a square.
  bool get isRectangle => rows != columns;

  /// Returns the color of the module at ([x], [y]) from the top left, or `null` for a module of the words.
  bool? patternAt(int x, int y) {
    final (column, row) = (x % _regionColumns, y % _regionRows);
    if (column == 0 || row == _regionRows - 1) return true;
    if (row == 0) return column.isEven;
    return column == _regionColumns - 1 ? row.isOdd : null;
  }

  /// The position `y * columns + x` of each bit of each word. The highest bit of a word is first.
  late final List<int> positions = _toCode(placement.positions);

  /// The positions in the corner that have no word, but are dark.
  late final List<int> fillers = _toCode(placement.fillers);

  /// The positions in the modules without the lines of the regions.
  late final WordPlacement placement = placeWords(
    rows: rows - 2 * (rows ~/ _regionRows),
    columns: columns - 2 * (columns ~/ _regionColumns),
  );

  /// Adds the lines of the regions to positions that do not have them.
  List<int> _toCode(List<int> positions) {
    final (width, height) = (_regionColumns - 2, _regionRows - 2);
    final all = columns - 2 * (columns ~/ _regionColumns);
    int codeOf(int value, int inner) => value + 2 * (value ~/ inner) + 1;
    return [
      for (final position in positions) codeOf(position ~/ all, height) * columns + codeOf(position % all, width),
    ];
  }
}

DataMatrixSize _square(int side, int data, int parity, {int regions = 1, int blocks = 1}) =>
    ._(side, side, dataWords: data, parityWords: parity, regions: regions, blocks: blocks);

/// The square sizes, with the smallest first.
final List<DataMatrixSize> kSquareSizes = [
  _square(10, 3, 5),
  _square(12, 5, 7),
  _square(14, 8, 10),
  _square(16, 12, 12),
  _square(18, 18, 14),
  _square(20, 22, 18),
  _square(22, 30, 20),
  _square(24, 36, 24),
  _square(26, 44, 28),
  _square(32, 62, 36, regions: 2),
  _square(36, 86, 42, regions: 2),
  _square(40, 114, 48, regions: 2),
  _square(44, 144, 56, regions: 2),
  _square(48, 174, 68, regions: 2),
  _square(52, 204, 84, regions: 2, blocks: 2),
  _square(64, 280, 112, regions: 4, blocks: 2),
  _square(72, 368, 144, regions: 4, blocks: 4),
  _square(80, 456, 192, regions: 4, blocks: 4),
  _square(88, 576, 224, regions: 4, blocks: 4),
  _square(96, 696, 272, regions: 4, blocks: 4),
  _square(104, 816, 336, regions: 4, blocks: 6),
  _square(120, 1050, 408, regions: 6, blocks: 6),
  _square(132, 1304, 496, regions: 6, blocks: 8),
  _square(144, 1558, 620, regions: 6, blocks: 10),
];

/// The sizes that are not a square, with the smallest first.
final List<DataMatrixSize> kRectangleSizes = [
  ._(8, 18, dataWords: 5, parityWords: 7),
  ._(8, 32, dataWords: 10, parityWords: 11, regions: 2),
  ._(12, 26, dataWords: 16, parityWords: 14),
  ._(12, 36, dataWords: 22, parityWords: 18, regions: 2),
  ._(16, 36, dataWords: 32, parityWords: 24, regions: 2),
  ._(16, 48, dataWords: 49, parityWords: 28, regions: 2),
];
