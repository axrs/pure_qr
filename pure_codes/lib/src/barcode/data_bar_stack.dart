import 'dart:math' as math;

import 'package:pure_codes/src/barcode/barcode_format.dart';

/// The number of elements of a finder pattern with the characters at its two sides.
const _pairElements = 21;

/// The number of modules of such a pair in a GS1 DataBar Expanded.
const _pairModules = 49;

/// The number of finder patterns in a row of an Expanded Stacked that the encoder makes.
const _pairsPerRow = 2;

/// Below this height in modules, the omnidirectional code has the small form with one separator line.
const _smallHeight = 30;

/// The number of modules at the two ends of a separator line that are always light.
const _separatorBorder = 4;

/// The number of modules over a finder pattern for which a separator line has special rules.
const _finderModules = 13;

/// Rows of modules with the same content. The `height` is `null` for a row with data.
typedef StackRow = ({List<bool> modules, int? height});

/// Returns the rows of a stacked code whose elements in one row have the [widths]. The first element is a bar.
///
/// Returns `null` if the [format] has only one row. The [height] in modules selects the form of the separator lines.
List<StackRow>? stackRowsOf(BarcodeFormat format, List<int> widths, {required int height}) => switch (format) {
  .dataBarStacked => _omniRows(widths, isSmall: height < _smallHeight),
  .dataBarExpandedStacked => _expandedRows(widths),
  _ => null,
};

/// Returns the height of each of the [rows] in modules, for a code with a [height] for all of them.
List<int> rowHeightsOf(List<StackRow> rows, {required int height}) {
  final fixed = rows.fold(0, (sum, row) => sum + (row.height ?? 0));
  final count = rows.where((row) => row.height == null).length;
  final free = math.max(count, height - fixed);
  // In the small form, the heights of the two rows have the ratio 5 to 7.
  final first = rows.length == 3 ? math.max(1, free * 5 ~/ 12) : free ~/ count;
  final last = free - first * (count - 1);
  return [for (final (i, row) in rows.indexed) row.height ?? (i == rows.length - 1 ? last : first)];
}

List<StackRow> _omniRows(List<int> widths, {required bool isSmall}) {
  final top = _modulesOf([1, ...widths.sublist(0, 1 + _pairElements), 1, 1], isDark: false);
  final bottom = _modulesOf([1, 1, ...widths.sublist(1 + _pairElements)], isDark: true);
  if (isSmall) return [_row(top), _line(_sharedLine(top, bottom)), _row(bottom)];
  final finder = widths.sublist(1 + _pairElements + 8, 1 + _pairElements + 13);
  final above = _separatorOf(bottom);
  // Over the finder pattern 3, the one dark module is at a special position.
  final isThree = finder[2] == 9 && finder[3] == 1 && finder[4] == 3;
  isThree ? above.setAll(19, [for (var i = 0; i < _finderModules; i++) i == 10]) : _alternate(above, bottom, from: 19);
  return [
    _row(top),
    _line(_alternate(_separatorOf(top), top, from: 18)),
    _line(_middleLine(top.length)),
    _line(above),
    _row(bottom),
  ];
}

/// A row with data of an Expanded Stacked, with its number of finder patterns.
///
/// Some rows are a mirror. The others can start with a space that is wider by `shift` modules.
typedef _DataRow = ({List<bool> modules, bool isMirrored, int shift, int pairs});

List<StackRow> _expandedRows(List<int> widths) {
  final data = _dataOf(widths);
  const perRow = _pairsPerRow * _pairElements;
  final rows = [
    for (var start = 0; start < data.length; start += perRow)
      _dataRowOf(data.skip(start).take(perRow).toList(), isEvenRow: (start ~/ perRow).isOdd),
  ];
  final width = rows.first.modules.length;
  return [
    for (final (i, row) in rows.indexed) ...[
      if (i > 0) ...[
        _line(_filled(_expandedSeparatorOf(rows[i - 1]), width)),
        _line(_middleLine(width)),
        _line(_filled(_expandedSeparatorOf(row), width)),
      ],
      _row(_filled(row.modules, width)),
    ],
  ];
}

_DataRow _dataRowOf(List<int> widths, {required bool isEvenRow}) {
  final pairs = (widths.length + 8) ~/ _pairElements;
  // A mirror would change the colors of a row with an odd number of finder patterns. It gets a wider space instead.
  final isMirrored = isEvenRow && pairs.isEven;
  final shift = isEvenRow && !isMirrored ? 1 : 0;
  final modules = _modulesOf([1 + shift, 1, ...widths, 1, 1], isDark: false);
  return (
    modules: isMirrored ? modules.reversed.toList() : modules,
    isMirrored: isMirrored,
    shift: shift,
    pairs: pairs,
  );
}

List<bool> _expandedSeparatorOf(_DataRow row) {
  final (:modules, :isMirrored, :shift, :pairs) = row;
  final line = _separatorOf(modules, shift: shift);
  for (var pair = 0; pair < pairs; pair++) {
    // The finder patterns are in turn from left to right and from right to left.
    final from = _pairModules * pair + (pair.isEven ? 19 : 21) + shift;
    final start = isMirrored ? modules.length - from - _finderModules : from;
    _alternate(line, modules, from: start, isLeft: !isMirrored);
  }
  return line;
}

/// Returns the [widths] without the guards at the start and at the end.
List<int> _dataOf(List<int> widths) {
  // The last finder pattern can have a character at only one side. The guard at the end has 1 or 2 elements.
  final rest = (widths.length - 3) % _pairElements;
  return widths.sublist(1, widths.length - (rest == 0 || rest == _pairElements - 8 ? 2 : 1));
}

StackRow _row(List<bool> modules) => (modules: modules, height: null);

StackRow _line(List<bool> modules) => (modules: modules, height: 1);

List<bool> _filled(List<bool> modules, int width) => [
  ...modules,
  for (var i = modules.length; i < width; i++) false,
];

List<bool> _modulesOf(List<int> widths, {required bool isDark}) => [
  for (final (i, width) in widths.indexed)
    for (var k = 0; k < width; k++) i.isEven == isDark,
];

/// Returns the opposite colors of [row], with light ends.
List<bool> _separatorOf(List<bool> row, {int shift = 0}) => [
  for (final (i, isDark) in row.indexed) i >= _separatorBorder + shift && i < row.length - _separatorBorder && !isDark,
];

/// Changes the [line] over a finder pattern of [row]: its light modules get alternate colors, with a dark one first.
List<bool> _alternate(List<bool> line, List<bool> row, {required int from, bool isLeft = true}) {
  var isDark = true;
  for (var i = 0; i < _finderModules; i++) {
    final at = isLeft ? from + i : from + _finderModules - 1 - i;
    line[at] = !row[at] && isDark;
    isDark = row[at] || !isDark;
  }
  return line;
}

List<bool> _middleLine(int width) => [
  for (var i = 0; i < width; i++) i.isOdd && i > _separatorBorder && i < width - _separatorBorder,
];

/// Returns the one separator line of the small form, between the rows [top] and [bottom].
List<bool> _sharedLine(List<bool> top, List<bool> bottom) {
  final line = [...top];
  for (var i = 1; i < top.length; i++) {
    line[i] = top[i] == bottom[i] ? !top[i] : !line[i - 1];
  }
  return [
    for (final (i, isDark) in line.indexed) i >= _separatorBorder && i < line.length - _separatorBorder && isDark,
  ];
}
