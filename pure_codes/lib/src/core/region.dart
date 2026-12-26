import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_codes/src/core/bitmap.dart';

/// An area of connected pixels with one color. It has only the first and the last pixel of each row.
final class Region {
  /// Creates an empty region for the rows from [top] to [bottom].
  Region({required this.isDark, required this.top, required this.bottom})
    : lefts = Int32List(bottom - top + 1)..fillRange(0, bottom - top + 1, _noPixel),
      rights = Int32List(bottom - top + 1);

  static const _noPixel = 0x7FFFFFFF;

  /// `true` if the pixels are dark.
  final bool isDark;

  /// The first row.
  final int top;

  /// The last row.
  final int bottom;

  /// The first pixel of each row, from [top].
  final Int32List lefts;

  /// The position after the last pixel of each row, from [top].
  final Int32List rights;

  void _add(int y, {required int start, required int end}) {
    final row = y - top;
    lefts[row] = math.min(lefts[row], start);
    rights[row] = math.max(rights[row], end);
  }

  /// Returns the same region without the rows at the top and at the bottom that have no pixels.
  Region _withoutEmptyRows() {
    final first = lefts.indexWhere((left) => left != _noPixel);
    final last = lefts.lastIndexWhere((left) => left != _noPixel);
    return Region(isDark: isDark, top: top + first, bottom: top + last)
      ..lefts.setAll(0, lefts.sublist(first, last + 1))
      ..rights.setAll(0, rights.sublist(first, last + 1));
  }
}

/// The first and the last row and column of a part of an image.
typedef PixelBox = ({int left, int top, int right, int bottom});

extension on PixelBox {
  int get shortSide => math.min(right - left, bottom - top + 1);
  int get longSide => math.max(right - left, bottom - top + 1);
}

/// Returns the regions of [bitmap] that can be the ring of a code. See [RegionMap.largest].
List<Region> findRegions(Bitmap bitmap, {required int minSide, required int limit}) =>
    RegionMap(bitmap).largest(minSide: minSide, limit: limit);

/// The smallest side of a region in a [RegionMap], in pixels.
const _minRegionSide = 10;

/// All the regions of a bitmap that can be a code or the ring of a code.
final class RegionMap {
  /// Finds the regions of [bitmap].
  factory RegionMap(Bitmap bitmap) {
    final runs = _Runs.of(bitmap);
    final roots = _connect(runs);
    final boxes = _boxesOf(runs, roots).entries.where((entry) => _canBeRing(entry.value, _minRegionSide)).toList()
      ..sort((a, b) => b.value.longSide.compareTo(a.value.longSide));
    return ._(runs, roots, boxes);
  }

  RegionMap._(this._runs, this._roots, this._boxes);

  final _Runs _runs;
  final Int32List _roots;

  /// The root and the box of each region, with the largest first.
  final List<MapEntry<int, PixelBox>> _boxes;

  /// The regions that a scanner used, by their root.
  final Map<int, Region> _regions = {};

  /// Returns the regions with a side of [minSide] pixels or more that are not much longer than they are wide.
  ///
  /// The largest is the first, and there is a maximum of [limit] regions. The smallest value of [minSide] is 10.
  List<Region> largest({required int minSide, required int limit}) {
    final boxes = _boxes.where((entry) => _canBeRing(entry.value, minSide)).take(limit).toList();
    final missing = {
      for (final MapEntry(key: root, value: box) in boxes)
        if (!_regions.containsKey(root)) root: Region(isDark: _runs.isDark(root), top: box.top, bottom: box.bottom),
    };
    if (missing.isNotEmpty) {
      _runs.forEach((run, y, start, end) => missing[_roots[run]]?._add(y, start: start, end: end));
      _regions.addAll(missing);
    }
    return [for (final MapEntry(key: root) in boxes) ?_regions[root]];
  }
}

/// The largest ratio of the sides of a region. A code that the camera sees from the side is not square.
const _maxRatio = 5;

bool _canBeRing(PixelBox box, int minSide) => box.shortSide >= minSide && box.longSide <= box.shortSide * _maxRatio;

/// The horizontal lines of pixels with one color, row by row. The color changes between two runs of a row.
final class _Runs {
  _Runs._({required this.width, required this.rowStarts, required this.starts, required this.colors});

  factory _Runs.of(Bitmap bitmap) {
    final starts = <int>[];
    final rowStarts = Int32List(bitmap.height + 1);
    final colors = Uint8List(bitmap.height);
    for (var y = 0; y < bitmap.height; y++) {
      rowStarts[y] = starts.length;
      colors[y] = bitmap.valueWords[y * bitmap.wordsPerRow] & 1;
      _addRow(bitmap, y, out: starts);
    }
    rowStarts[bitmap.height] = starts.length;
    return ._(width: bitmap.width, rowStarts: rowStarts, starts: .fromList(starts), colors: colors);
  }

  final int width;

  /// The first run of each row, and then the number of runs.
  final Int32List rowStarts;

  /// The first pixel of each run.
  final Int32List starts;

  /// The color of the first run of each row, with 1 for dark.
  final Uint8List colors;

  int get length => starts.length;

  int endOf(int run, int y) => run + 1 < rowStarts[y + 1] ? starts[run + 1] : width;

  bool isDark(int run) {
    var y = 0;
    while (rowStarts[y + 1] <= run) {
      y++;
    }
    return (run - rowStarts[y] + colors[y]).isOdd;
  }

  void forEach(void Function(int run, int y, int start, int end) visit) {
    for (var y = 0; y + 1 < rowStarts.length; y++) {
      for (var run = rowStarts[y]; run < rowStarts[y + 1]; run++) {
        visit(run, y, starts[run], endOf(run, y));
      }
    }
  }

  /// Adds the start of each run of a row to [out]. A bit of `edges` is set if the pixel before it has another color.
  static void _addRow(Bitmap bitmap, int y, {required List<int> out}) {
    out.add(0);
    final first = y * bitmap.wordsPerRow;
    var before = bitmap.valueWords[first] & 1;
    for (var i = 0; i < bitmap.wordsPerRow; i++) {
      final word = bitmap.valueWords[first + i];
      var edges = word ^ ((word << 1 & 0xFFFFFFFF) | before);
      if (i == bitmap.wordsPerRow - 1) edges &= bitmap.tailMask;
      before = word >> 31;
      while (edges != 0) {
        final rest = edges & (edges - 1);
        out.add(i * 32 + (edges ^ rest).bitLength - 1);
        edges = rest;
      }
    }
  }
}

/// Returns the root of each run. Two runs with the same root are in one region.
Int32List _connect(_Runs runs) {
  final parents = Int32List(runs.length);
  for (var i = 0; i < parents.length; i++) {
    parents[i] = i;
  }
  for (var y = 1; y + 1 < runs.rowStarts.length; y++) {
    _connectRows(runs, y, parents: parents);
  }
  for (var i = 0; i < parents.length; i++) {
    parents[i] = parents[parents[i]];
  }
  return parents;
}

/// Connects the runs of the row [y] with the runs of the row above.
///
/// Dark runs that touch only at a corner are connected also. This keeps a thin dark ring closed if the code is turned.
void _connectRows(_Runs runs, int y, {required Int32List parents}) {
  var above = runs.rowStarts[y - 1];
  var run = runs.rowStarts[y];
  final firstIsDark = runs.colors[y] == 1;
  final offset = runs.rowStarts[y - 1] + runs.colors[y - 1] + runs.rowStarts[y] + runs.colors[y];
  while (above < runs.rowStarts[y] && run < runs.rowStarts[y + 1]) {
    final (aboveEnd, runEnd) = (runs.endOf(above, y - 1), runs.endOf(run, y));
    final hasSameColor = (above + run - offset).isEven;
    if (hasSameColor) _join(parents, above, run);
    if (aboveEnd == runEnd && !hasSameColor) {
      // The run of the other row that starts here has the same color, and touches at a corner.
      final isDark = (run - runs.rowStarts[y]).isEven == firstIsDark;
      if (isDark && above + 1 < runs.rowStarts[y]) _join(parents, above + 1, run);
      if (!isDark && run + 1 < runs.rowStarts[y + 1]) _join(parents, above, run + 1);
    }
    if (aboveEnd <= runEnd) above++;
    if (runEnd <= aboveEnd) run++;
  }
}

/// Connects two regions. The root is the lowest run, thus each parent is before its child.
void _join(Int32List parents, int a, int b) {
  final (rootA, rootB) = (_rootOf(parents, a), _rootOf(parents, b));
  if (rootA < rootB) {
    parents[rootB] = rootA;
  } else {
    parents[rootA] = rootB;
  }
}

int _rootOf(Int32List parents, int run) {
  var root = run;
  while (parents[root] != root) {
    root = parents[root] = parents[parents[root]];
  }
  return root;
}

Map<int, PixelBox> _boxesOf(_Runs runs, Int32List roots) {
  final bounds = Int32List(roots.length * 4);
  runs.forEach((run, y, start, end) {
    final i = roots[run] * 4;
    // The root is the first run of its region.
    if (roots[run] == run) {
      bounds[i] = start;
      bounds[i + 1] = y;
    }
    bounds[i] = math.min(bounds[i], start);
    bounds[i + 2] = math.max(bounds[i + 2], end);
    bounds[i + 3] = y;
  });
  return {
    for (var run = 0; run < roots.length; run++)
      if (roots[run] == run)
        run: (left: bounds[run * 4], top: bounds[run * 4 + 1], right: bounds[run * 4 + 2], bottom: bounds[run * 4 + 3]),
  };
}

/// Returns the region with the pixel ([x], [y]), or `null` if a side of it is longer than [maxSide] pixels.
Region? regionAt(Bitmap bitmap, {required int x, required int y, required int maxSide}) {
  if (!bitmap.isInside(x: x, y: y)) return null;
  final isDark = bitmap.get(x: x, y: y);
  final (left, top, side) = (x - maxSide, y - maxSide, 2 * maxSide + 1);
  final seen = Uint8List(side * side);
  final waiting = [maxSide * side + maxSide];
  seen[waiting.first] = 1;
  final region = Region(isDark: isDark, top: top, bottom: top + side - 1);
  while (waiting.isNotEmpty) {
    final position = waiting.removeLast();
    final (column, row) = (position % side, position ~/ side);
    if (column == 0 || row == 0 || column == side - 1 || row == side - 1) return null;
    region._add(top + row, start: left + column, end: left + column + 1);
    for (final next in [position - 1, position + 1, position - side, position + side]) {
      if (seen[next] == 1) continue;
      seen[next] = 1;
      final (nextX, nextY) = (left + next % side, top + next ~/ side);
      if (bitmap.isInside(x: nextX, y: nextY) && bitmap.get(x: nextX, y: nextY) == isDark) waiting.add(next);
    }
  }
  return region._withoutEmptyRows();
}

/// Returns the pixels in [box] with the color [isDark] for which [isPart] is `true`, or `null` if there are none.
Region? regionIn(Bitmap bitmap, PixelBox box, {required bool isDark, required bool Function(int x, int y) isPart}) {
  final region = Region(isDark: isDark, top: box.top, bottom: box.bottom);
  var isEmpty = true;
  for (var y = box.top; y <= box.bottom; y++) {
    // A region has only the first and the last pixel of each row, so do not examine the pixels between them.
    bool isIn(int x) => bitmap.get(x: x, y: y) == isDark && isPart(x, y);
    var first = box.left;
    while (first <= box.right && !isIn(first)) {
      first++;
    }
    if (first > box.right) continue;
    var last = box.right;
    while (!isIn(last)) {
      last--;
    }
    region._add(y, start: first, end: last + 1);
    isEmpty = false;
  }
  return isEmpty ? null : region._withoutEmptyRows();
}
