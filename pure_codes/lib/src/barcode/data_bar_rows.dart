import 'package:pure_codes/src/barcode/data_bar_expanded.dart';
import 'package:pure_codes/src/barcode/data_bar_omni.dart';
import 'package:pure_codes/src/barcode/data_bar_reader.dart';
import 'package:pure_codes/src/barcode/data_bar_table.dart';
import 'package:pure_codes/src/barcode/line_elements.dart';
import 'package:pure_codes/src/barcode/line_reading.dart';

/// The number of elements of a character, and of a finder pattern with a character at each side.
const _characterElements = 8;
const _pairElements = 21;

/// The number of elements of the first and of the second row of a stacked code, from the first bar to the last bar.
const _topElements = 23;
const _bottomElements = 25;

/// The number of elements of the shortest row of an Expanded Stacked: one character and a finder pattern.
const _shortElements = 15;

/// The smallest and the largest width of a character, as a part of the width of a finder pattern.
///
/// The correct widths are 15 to 17 modules, and a finder pattern has 15.
const _minCharacter = 0.83;
const _maxCharacter = 1.33;

/// The largest width of a bar or a space of the guard at the end of a row, in modules.
const _maxGuard = 2;

/// The largest number of finder patterns in a code.
const _maxPairs = 11;

/// A part of an Expanded: a finder pattern and the values of the characters at its two sides.
///
/// The field `isReversed` is `true` if the pattern goes from right to left. The last part of a code can have one value.
typedef ExpandedPair = ({int finder, bool isReversed, List<int> values});

/// The number of elements of the shortest row, with the space before it.
const kMinRowElements = _shortElements + 1;

/// Reads the first or the second row of a GS1 DataBar Stacked. Returns `null` if there is none.
///
/// The text of the reading is a list of numbers for [stackedDigitsOf]: the row, the finder pattern and the two values.
LineReading? readStackedRow(LineElements elements, int first) =>
    _readOmniRow(elements, first, isTop: true) ?? _readOmniRow(elements, first, isTop: false);

LineReading? _readOmniRow(LineElements elements, int first, {required bool isTop}) {
  final count = isTop ? _topElements : _bottomElements;
  final start = first + (isTop ? 1 : 2);
  if (first + count > elements.length || !_hasFirstCharacter(elements, start)) return null;
  final finderAt = start + _characterElements;
  if (!_canBeFinder(elements, finderAt, isReversed: !isTop)) return null;
  final finder = dataBarFinderOn(elements, finderAt, patterns: kDataBarFinders, isReversed: !isTop);
  if (finder == null || !_hasGuards(elements, first, count, module: finder.module)) return null;
  int? valueAt(int at, {required bool isOutside, required bool isReversed}) => dataBarValueAt(
    elements,
    at,
    finder,
    patterns: isOutside ? kDataBarOutside : kDataBarInside,
    modules: isOutside ? kDataBarOutsideModules : kDataBarInsideModules,
    isReversed: isReversed,
  );
  final left = valueAt(start, isOutside: isTop, isReversed: false);
  final right = left == null ? null : valueAt(start + 13, isOutside: !isTop, isReversed: true);
  if (left == null || right == null) return null;
  final values = isTop ? [0, finder.index, left, right] : [1, finder.index, right, left];
  return (format: .dataBarStacked, text: values.join(','), first: first, count: count);
}

/// Returns the digits of the two rows of a stacked code, or `null` if the rows do not agree.
String? stackedDigitsOf(String first, String second) {
  final [topRow, left, a, b] = _numbersOf(first);
  final [bottomRow, right, c, d] = _numbersOf(second);
  return topRow != 0 || bottomRow != 1 ? null : dataBarDigitsOf([a, b, c, d], left: left, right: right);
}

List<int> _numbersOf(String text) => [for (final number in text.split(',')) int.parse(number)];

/// Reads one row of a GS1 DataBar Expanded Stacked. Returns `null` if there is none.
///
/// The text of the reading is for [expandedPairsOf].
LineReading? readExpandedRow(LineElements elements, int first) {
  // A row starts with a bar, or with a bar and a space.
  for (var guard = 1; guard <= 2; guard++) {
    if (!_hasFirstCharacter(elements, first + guard)) continue;
    final (:pairs, :end, :module) = _pairsFrom(elements, first + guard);
    if (pairs.isEmpty) continue;
    // The guard at the end has a space and a bar, or only a bar.
    final last = end.isOdd ? end : end + 1;
    final count = last - first + 1;
    if (last >= elements.length || !_hasGuards(elements, first, count, module: module)) continue;
    return (format: .dataBarExpandedStacked, text: pairs.map(_textOf).join(';'), first: first, count: count);
  }
  return null;
}

({List<ExpandedPair> pairs, int end, double module}) _pairsFrom(LineElements elements, int start) {
  final pairs = <ExpandedPair>[];
  var (at, module) = (start, 0.0);
  while (pairs.length < _maxPairs) {
    final next = _pairAt(elements, at, isReversed: false) ?? _pairAt(elements, at, isReversed: true);
    if (next == null) break;
    pairs.add(next.pair);
    final isFull = next.pair.values.length == 2;
    (at, module) = (at + (isFull ? _pairElements : _pairElements - _characterElements), next.module);
    if (!isFull) break;
  }
  return (pairs: pairs, end: at, module: module);
}

({ExpandedPair pair, double module})? _pairAt(LineElements elements, int at, {required bool isReversed}) {
  final finderAt = at + _characterElements;
  if (!_canBeFinder(elements, finderAt, isReversed: isReversed, canEnd: true)) return null;
  final finder = dataBarFinderOn(elements, finderAt, patterns: kExpandedFinders, isReversed: isReversed);
  if (finder == null) return null;
  int? valueAt(int at, {required bool isReversed}) => dataBarValueAt(
    elements,
    at,
    finder,
    patterns: kExpandedCharacters,
    modules: kExpandedModules,
    isReversed: isReversed,
  );
  final left = valueAt(at, isReversed: false);
  if (left == null) return null;
  final right = valueAt(finderAt + 5, isReversed: true);
  return (pair: (finder: finder.index, isReversed: isReversed, values: [left, ?right]), module: finder.module);
}

String _textOf(ExpandedPair pair) => [pair.finder, pair.isReversed ? 1 : 0, ...pair.values].join(',');

/// Returns the pairs of a row from the text of [readExpandedRow].
List<ExpandedPair> expandedPairsOf(String text) => [
  for (final part in text.split(';'))
    if (_numbersOf(part) case [final finder, final direction, ...final values])
      (finder: finder, isReversed: direction == 1, values: values),
];

/// Returns the finder patterns of a code whose first character is [check], or `null` if it is not correct.
List<int>? expandedFindersOf(int check) {
  final count = expandedCountOf(check);
  return count == null ? null : kExpandedSequences[(count + 1) ~/ 2 - 2];
}

/// Returns `true` if the elements from [at] have the widths of the first character of a row and a finder pattern.
///
/// The element before [at] is a part of the guard, so it is thin.
///
/// The scanner examines each bar of the image, so the reader must refuse most of the positions with this check.
bool _hasFirstCharacter(LineElements elements, int at) {
  final next = at + _characterElements;
  return next + 5 <= elements.length &&
      elements.widthOf(at - 1) < _maxGuard * elements.spanOf(next, 5) / kDataBarFinderModules &&
      _isCharacter(elements.spanOf(at, _characterElements), finder: elements.spanOf(next, 5));
}

bool _isCharacter(double width, {required double finder}) =>
    width > _minCharacter * finder && width < _maxCharacter * finder;

/// Returns `true` if a finder pattern at [at] is possible after a character. This check is fast.
bool _canBeFinder(LineElements elements, int at, {required bool isReversed, bool canEnd = false}) {
  if (at + 5 > elements.length) return false;
  final module = elements.spanOf(at, 5) / kDataBarFinderModules;
  final thin = elements.spanOf(isReversed ? at : at + 3, 2);
  if (thin < 1.4 * module || thin > 2.6 * module) return false;
  // The last finder pattern of an Expanded can have only the thin guard after it.
  bool isEnd(int first) => first < elements.length && elements.widthOf(first) < _maxGuard * module;
  final next = at + 5;
  final isCharacter =
      next + _characterElements <= elements.length &&
      _isCharacter(elements.spanOf(next, _characterElements), finder: kDataBarFinderModules * module);
  return isCharacter || (canEnd && isEnd(next));
}

/// Returns `true` if the first bar and the last bar of a row have one module. The ink can make them wider.
bool _hasGuards(LineElements elements, int first, int count, {required double module}) =>
    elements.widthOf(first) < _maxGuard * module && elements.widthOf(first + count - 1) < _maxGuard * module;
