import 'package:pure_codes/src/barcode/data_bar_expanded.dart';
import 'package:pure_codes/src/barcode/data_bar_rows.dart';
import 'package:pure_codes/src/barcode/line_hit.dart';
import 'package:pure_codes/src/core/image_point.dart';

/// The largest distance between the left ends of two rows, as a part of the width of the first row.
const _maxShift = 0.15;

/// The largest and the smallest distance between two rows, as a part of the width of the first row.
const _minStep = 0.03;
const _maxStep = 2.0;

/// The number of different rows that the search tries at one position of a code.
const _maxTries = 2;

/// The hits of one row, and the average of their ends.
typedef _Row = ({List<LineHit> hits, ImagePoint from, ImagePoint to});

/// A row below a different one, and the distance to it as a part of the width of the first row.
typedef _Below = ({_Row row, double distance});

/// Returns the stacked codes with the rows in [groups]. Each group has the hits of one row.
///
/// The result has the hits of all the rows of a code, with its full text and the width of its first row.
List<List<LineHit>> joinRows(List<List<LineHit>> groups) {
  final rows = [
    for (final hits in groups)
      (
        hits: hits,
        from: _averageOf([for (final hit in hits) hit.from]),
        to: _averageOf([for (final hit in hits) hit.to]),
      ),
  ];
  return [
    for (final row in rows)
      if (row.hits.first.format == .dataBarStacked) ?_stackedFrom(row, rows) else ?_expandedFrom(row, rows),
  ];
}

ImagePoint _averageOf(List<ImagePoint> points) {
  final sum = points.reduce((a, b) => (x: a.x + b.x, y: a.y + b.y));
  return (x: sum.x / points.length, y: sum.y / points.length);
}

String _textOf(_Row row) => row.hits.first.text;

List<LineHit>? _stackedFrom(_Row first, List<_Row> rows) {
  for (final (:row, distance: _) in _rowsBelow(first, rows)) {
    final digits = stackedDigitsOf(_textOf(first), _textOf(row));
    if (digits != null) return _joined([first, row], digits);
  }
  return null;
}

List<LineHit>? _expandedFrom(_Row first, List<_Row> rows) {
  final start = expandedPairsOf(_textOf(first));
  final finders = expandedFindersOf(start.first.values.first);
  if (finders == null || start.length >= finders.length || !_isNext(start, finders, isOdd: false)) return null;
  return _complete([first], _rowsBelow(first, rows), finders: finders);
}

/// Adds rows of [below] to the rows in [own] until the code is complete. Returns `null` if no rows give a correct code.
///
/// Damage or a line across two rows can give a wrong row or a part of one. It has fewer hits or fewer characters, so the
/// function tries the strongest rows first. The check of the code selects the correct ones.
List<LineHit>? _complete(List<_Row> own, List<_Below> below, {required List<int> finders}) {
  final pairs = [for (final row in own) ...expandedPairsOf(_textOf(row))];
  if (pairs.length == finders.length) {
    final values = [for (final pair in pairs) ...pair.values];
    final text = values.length == expandedCountOf(values.first) ? expandedTextOf(values) : null;
    return text == null ? null : _joined(own, text);
  }
  final next = [
    for (final (:row, distance: _) in below)
      if (_isNext(expandedPairsOf(_textOf(row)), finders.sublist(pairs.length), isOdd: pairs.length.isOdd)) row,
  ]..sort((a, b) => _strengthOf(b).compareTo(_strengthOf(a)));
  for (final row in next.take(_maxTries)) {
    final hits = _complete([...own, row], below, finders: finders);
    if (hits != null) return hits;
  }
  return null;
}

/// Returns the number of characters in all the hits of a row.
int _strengthOf(_Row row) => row.hits.length * _textOf(row).split(RegExp('[,;]')).length;

/// Returns `true` if the finder patterns of [pairs] are the first ones of [finders]. Each second one is reversed.
///
/// Only the last pair of the code can have one character.
bool _isNext(List<ExpandedPair> pairs, List<int> finders, {required bool isOdd}) =>
    pairs.length <= finders.length &&
    pairs.indexed.every((entry) {
      final (i, pair) = entry;
      return pair.finder == finders[i] &&
          pair.isReversed == (i.isOdd != isOdd) &&
          (pair.values.length == 2 || i == finders.length - 1);
    });

/// Returns the rows below [first] with the same left end, from the nearest to the farthest.
///
/// Some rows of a code go from right to left. The function turns them.
List<_Below> _rowsBelow(_Row first, List<_Row> rows) {
  final (dx, dy) = (first.to.x - first.from.x, first.to.y - first.from.y);
  final square = dx * dx + dy * dy;
  // Without a width, there is no direction.
  if (square == 0) return const [];
  final below = <_Below>[];
  for (final row in rows.where((row) => row.hits.first.format == first.hits.first.format)) {
    final isTurned = (row.to.x - row.from.x) * dx + (row.to.y - row.from.y) * dy < 0;
    final own = isTurned ? (hits: [...row.hits.map(turned)], from: row.to, to: row.from) : row;
    final (x, y) = (own.from.x - first.from.x, own.from.y - first.from.y);
    final distance = (y * dx - x * dy) / square;
    if (((x * dx + y * dy) / square).abs() <= _maxShift && distance >= _minStep) {
      below.add((row: own, distance: distance));
    }
  }
  below.sort((a, b) => a.distance.compareTo(b.distance));
  return [
    // A row with a larger distance belongs to a different code. In a long code, each row has a near neighbor.
    for (final (i, entry) in below.indexed)
      if (entry.distance - (i == 0 ? 0 : below[i - 1].distance) < _maxStep) entry,
  ];
}

/// Returns the hits of the [rows] with the full [text]. The last row can be short, so each gets the width of the first.
List<LineHit> _joined(List<_Row> rows, String text) {
  final (:from, :to, hits: _) = rows.first;
  return [
    for (final row in rows)
      for (final hit in row.hits)
        (
          format: hit.format,
          text: text,
          from: hit.from,
          to: (x: hit.from.x + to.x - from.x, y: hit.from.y + to.y - from.y),
        ),
  ];
}
