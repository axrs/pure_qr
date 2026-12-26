import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_codes/src/barcode/deblur.dart';
import 'package:pure_codes/src/barcode/line_elements.dart';
import 'package:pure_codes/src/core/gray_view.dart';
import 'package:pure_codes/src/core/module_map.dart';
import 'package:pure_codes/src/core/quad.dart';
import 'package:pure_codes/src/pdf417/guard_finder.dart';
import 'package:pure_codes/src/pdf417/pdf417_layout.dart';
import 'package:pure_codes/src/pdf417/pdf417_table.dart';

/// The number of lines that the reader uses to find the size of the code.
const _sizeLines = 90;

/// The smallest number of words from rows after the last one that shows a wrong number of rows.
const _minExtra = 5;

/// The middles of the wide bars at the start and at the end, in modules from the start, and from the end.
const _startMiddle = 4.0;
const _endMiddle = 14.5;

/// The light modules at the two ends of a line.
const _margin = 1.5;

/// The number of positions for each module on a line.
const _reads = 5;

/// The positions of the lines in a row. The last ones are averages.
const _lines = [(0.25, 0.0), (0.5, 0.0), (0.75, 0.0), (0.5, 0.25), (0.35, 0.15), (0.65, 0.15)];

/// The largest distance between an edge and its expected position, in modules.
const _maxShift = 3.0;

/// A word at the left or at the right side of the data, and the height of its line from 0 to 1.
typedef _SideWord = ({Pdf417Word word, bool isLeft, double height});

/// Returns the row that the word gives, from 0.
int _rowOf(_SideWord side) => 3 * (side.word.value ~/ 30) + side.word.group;

/// Reads the code words between four points: the ends of the wide bars at the start and at the end of the code.
final class Pdf417Reader {
  /// Creates a reader for the [corners]: top left, top right, bottom right and bottom left.
  ///
  /// The module is the width of a module in the image, and the blur is the blur to remove from the lines, in modules.
  Pdf417Reader(this._gray, this.corners, {required this._module, this._blur = 0});

  final GrayView _gray;
  final double _module;
  final double _blur;

  /// The ends of the middles of the two wide bars.
  final Quad corners;

  /// Returns the size that the most words at the sides give, or `null` if they do not agree.
  Pdf417Layout? readLayout() {
    final votes = List.generate(3, (_) => <int, int>{});
    for (final (word: (:group, :value), :isLeft, height: _) in _sides) {
      final part = votes[(group + (isLeft ? 0 : 2)) % 3];
      part[value % 30] = (part[value % 30] ?? 0) + 1;
    }
    if (votes.any((part) => part.isEmpty)) return null;
    final [third, levelAndRest, columns] = [
      for (final part in votes) part.entries.reduce((a, b) => b.value > a.value ? b : a).key,
    ];
    final layout = (columns: columns + 1, rows: 3 * third + levelAndRest % 3 + 1, level: levelAndRest ~/ 3);
    // Some generators write a number of rows that is 3 too small. The numbers of the last rows show this.
    final extra = _sides.where((side) => _rowOf(side) >= layout.rows && _rowOf(side) < layout.rows + 3).length;
    final corrected = (columns: layout.columns, rows: layout.rows + (extra < _minExtra ? 0 : 3), level: layout.level);
    return _isPermitted(corrected) ? corrected : null;
  }

  /// The map from an area with the side 1 to the area between the corners.
  late final ModuleMap _area = ModuleMap(
    corners: corners,
    modules: const [(x: 0, y: 0), (x: 1, y: 0), (x: 1, y: 1), (x: 0, y: 1)],
  );

  /// The words at the two sides that have the size, on lines with the same distance.
  late final List<_SideWord> _sides = [
    for (var i = 0; i < _sizeLines; i++) ..._sideWordsAt((i + 0.5) / _sizeLines),
  ];

  /// Returns the words at the two sides of the line at the [height], which is from 0 to 1.
  Iterable<_SideWord> _sideWordsAt(double height) sync* {
    // The size is not known, so read positions with the same distance, and measure the elements in pixels.
    final (from, to) = (_area.pointAt(0, height), _area.pointAt(1, height));
    final length = math.sqrt((to.x - from.x) * (to.x - from.x) + (to.y - from.y) * (to.y - from.y));
    final margin = 0.2 * length;
    final count = (2 * (length + 2 * margin)).ceil();
    final values = Float64List(count);
    for (var i = 0; i < count; i++) {
      final part = (i / 2 - margin) / length;
      values[i] = _gray.at(from.x + part * (to.x - from.x), from.y + part * (to.y - from.y));
    }
    yield* _sideWordsOf(_elementsOf(values, module: 2 * _module, contrast: 0.25), margin, length, height: height);
  }

  Iterable<_SideWord> _sideWordsOf(
    LineElements elements,
    double margin,
    double length, {
    required double height,
  }) sync* {
    int barAt(double position) {
      final index = elements.edges.lastIndexWhere((edge) => edge <= position);
      return index.isOdd ? index : -1;
    }

    for (final (bar, isLeft) in [(barAt(2 * margin), true), (barAt(2 * (margin + length)), false)]) {
      if (bar < 0 || !isGuard(elements, bar, isLeft ? kPdf417Start : kPdf417Stop)) continue;
      final word = _wordAt(elements, isLeft ? bar + 8 : bar - 8);
      if (word != null && word.value < 900) yield (word: word, isLeft: isLeft, height: height);
    }
  }

  LineElements _elementsOf(Float64List values, {required double module, double contrast = 0.2}) =>
      _blur == 0 ? .find(values, contrast: contrast) : .find(deblur(values, sigma: _blur * module), contrast: 0.2);

  /// Returns the corners that agree with the numbers of the rows at the two sides, or `null` if there are too few.
  ///
  /// If an end of a wide bar is not visible, the first corners are not correct.
  Quad? correctedCorners(Pdf417Layout layout) {
    final ends = [
      for (final isLeft in const [true, false])
        _endsOf([
          for (final side in _sides)
            if (side.isLeft == isLeft) (row: _rowOf(side) + 0.5, height: side.height),
        ], layout.rows),
    ];
    if (ends case [(:final top, :final bottom), (top: final topRight, bottom: final bottomRight)]) {
      return [
        _area.pointAt(0, top),
        _area.pointAt(1, topRight),
        _area.pointAt(1, bottomRight),
        _area.pointAt(0, bottom),
      ];
    }
    return null;
  }

  /// Returns the code words with data, row by row. A word that the reader cannot read is `null`.
  List<int?> readWords(Pdf417Layout layout) {
    final (:columns, :rows, level: _) = layout;
    final map = _mapOf(layout);
    final votes = List.generate(columns * rows, (_) => <int, int>{});
    for (var row = 0; row < rows; row++) {
      for (final (middle, spread) in _lines) {
        final elements = _elementsAt(map, row + middle, spread: spread, width: widthOf(columns).toDouble());
        for (final (column, word) in _wordsOn(elements, columns)) {
          // On bent paper, the line can be in the row above or below. The group of the word shows this.
          final shift = (word.group - row + 1) % 3 - 1;
          if (row + shift < 0 || row + shift >= rows) continue;
          final own = votes[(row + shift) * columns + column];
          own[word.value] = (own[word.value] ?? 0) + (shift == 0 ? 3 : 1);
        }
      }
    }
    return [
      for (final own in votes) own.isEmpty ? null : own.entries.reduce((a, b) => b.value > a.value ? b : a).key,
    ];
  }

  /// Returns the map from the modules of a row and the number of the row to the image.
  ModuleMap _mapOf(Pdf417Layout layout) {
    final (left, right) = (_startMiddle, widthOf(layout.columns) - _endMiddle);
    final height = layout.rows.toDouble();
    return ModuleMap(
      corners: corners,
      modules: [(x: left, y: 0), (x: right, y: 0), (x: right, y: height), (x: left, y: height)],
    );
  }

  /// Returns the elements of the line at the height [y]. The line is an average of three lines if [spread] is not 0.
  LineElements _elementsAt(ModuleMap map, double y, {required double spread, required double width}) {
    final values = Float64List(((width + 2 * _margin) * _reads).round());
    final heights = spread == 0 ? [y] : [y - spread, y, y + spread];
    for (var i = 0; i < values.length; i++) {
      for (final height in heights) {
        values[i] += map.brightnessAt(_gray, i / _reads - _margin, height) / heights.length;
      }
    }
    return _elementsOf(values, module: _reads.toDouble());
  }

  /// Returns the words with data on a line, with their columns.
  Iterable<(int, Pdf417Word)> _wordsOn(LineElements elements, int columns) sync* {
    var shift = 0.0;
    var edge = 1;
    for (var column = 0; column < columns; column++) {
      final start = (_margin + kPdf417Modules * (column + 2) + shift) * _reads;
      // Go to the bar that starts the nearest to the expected position.
      while (edge + 2 < elements.edges.length && elements.edges[edge + 2] <= start) {
        edge += 2;
      }
      if (edge + 10 >= elements.edges.length) return;
      final isNext = elements.edges[edge + 2] - start < start - elements.edges[edge];
      final first = isNext ? edge + 2 : edge;
      final end = start + kPdf417Modules * _reads;
      if ((elements.edges[first] - start).abs() > _maxShift * _reads) continue;
      if ((elements.edges[first + 8] - end).abs() > _maxShift * _reads) continue;
      final word = _wordAt(elements, first);
      if (word == null) continue;
      shift += 0.5 * (elements.edges[first] - start) / _reads;
      yield (column, word);
    }
  }
}

/// Returns the heights of the start of the first row and of the end of the last row, from the heights of some rows.
({double top, double bottom})? _endsOf(List<({double row, double height})> sides, int rows) {
  final slopes = [
    for (final a in sides)
      for (final b in sides)
        if (b.row - a.row >= math.max(1, rows / 5)) (b.height - a.height) / (b.row - a.row),
  ]..sort();
  if (slopes.isEmpty) return null;
  final slope = slopes[slopes.length ~/ 2];
  // The middle value is correct also if some words are wrong.
  final tops = [for (final (:row, :height) in sides) height - row * slope]..sort();
  final top = tops[tops.length ~/ 2];
  return (top: top, bottom: top + rows * slope);
}

bool _isPermitted(Pdf417Layout layout) {
  final (:columns, :rows, :level) = layout;
  final words = columns * rows;
  return columns <= kPdf417MaxColumns &&
      rows >= kPdf417MinRows &&
      rows <= kPdf417MaxRows &&
      level <= 8 &&
      words <= kPdf417MaxWords &&
      words > parityCountOf(level);
}

/// Returns the code word whose first bar is the element [first], or `null` if there is none.
Pdf417Word? _wordAt(LineElements elements, int first) {
  if (first < 1 || first + 8 > elements.length) return null;
  final module = elements.spanOf(first, 8) / kPdf417Modules;
  return pdf417WordOf((i) => (elements.spanOf(first + i, 2) / module).round());
}
