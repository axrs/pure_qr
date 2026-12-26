import 'package:pure_codes/src/barcode/data_bar_expanded.dart';
import 'package:pure_codes/src/barcode/data_bar_omni.dart';
import 'package:pure_codes/src/barcode/data_bar_table.dart';
import 'package:pure_codes/src/barcode/element_matcher.dart';
import 'package:pure_codes/src/barcode/line_elements.dart';
import 'package:pure_codes/src/barcode/line_reading.dart';

/// The largest difference of a character and of a finder pattern. See [ElementMatcher.best].
const _maxCost = 1.2;

/// The largest width that the ink adds to a bar or removes from it, in modules.
const _maxGain = 0.6;

/// The largest part by which the module of a character differs from the module of the finder pattern next to it.
const _maxGrowth = 0.2;

/// The number of elements of a character and of a finder pattern.
const _characterElements = 8;
const _finderElements = 5;

/// The first finder pattern comes after the bar of the guard and one character.
const _finderAt = 1 + _characterElements;

/// The number of elements of an Omnidirectional, from the first bar to the last bar.
const _omniElements = 45;

/// The smallest code is an Expanded with 4 characters.
const _minElements = 45;

/// A finder pattern on a line: its number, the size of a module, and the width that the ink adds to a bar.
typedef DataBarFinder = ({int index, double module, double gain});

/// Returns `true` if the elements from [first] can be the start of a GS1 DataBar. This check is fast.
///
/// These codes need no quiet zone, so the reader must examine each bar.
bool canBeDataBar(LineElements elements, int first) {
  if (first + _minElements > elements.length) return false;
  final finder = first + _finderAt;
  final module = elements.spanOf(finder, _finderElements) / kDataBarFinderModules;
  // The last bar and the last space of the finder pattern have one module each. The ink does not change their sum.
  final thin = elements.spanOf(finder + 3, 2) / module;
  if (thin < 1.4 || thin > 2.6 || elements.widthOf(first) > 2 * module) return false;
  return [first + 1, finder + _finderElements].every((start) {
    final modules = elements.spanOf(start, _characterElements) / module;
    return modules > kDataBarInsideModules * (1 - _maxGrowth) && modules < kExpandedModules * (1 + _maxGrowth);
  });
}

/// Reads the GS1 DataBar Omnidirectional whose first bar is the element [first]. Returns `null` if there is none.
LineReading? readDataBar(LineElements elements, int first) {
  if (first + _omniElements > elements.length) return null;
  final left = dataBarFinderOn(elements, first + _finderAt, patterns: kDataBarFinders);
  if (left == null) return null;
  final right = dataBarFinderOn(elements, first + 30, patterns: kDataBarFinders, isReversed: true);
  if (right == null) return null;
  final values = [
    for (final (at, finder, isOutside, isReversed) in [
      (1, left, true, false),
      (14, left, false, true),
      (35, right, true, true),
      (22, right, false, false),
    ])
      ?_omniValueAt(elements, first + at, finder, isOutside: isOutside, isReversed: isReversed),
  ];
  if (values.length < 4) return null;
  final text = dataBarDigitsOf(values, left: left.index, right: right.index);
  return text == null ? null : (format: .dataBar, text: text, first: first, count: _omniElements);
}

int? _omniValueAt(
  LineElements elements,
  int first,
  DataBarFinder finder, {
  required bool isOutside,
  required bool isReversed,
}) => dataBarValueAt(
  elements,
  first,
  finder,
  patterns: isOutside ? kDataBarOutside : kDataBarInside,
  modules: isOutside ? kDataBarOutsideModules : kDataBarInsideModules,
  isReversed: isReversed,
);

/// Reads the GS1 DataBar Expanded whose first bar is the element [first]. Returns `null` if there is none.
LineReading? readDataBarExpanded(LineElements elements, int first) {
  final values = <int>[];
  var count = 2;
  for (var pair = 0; 2 * pair < count; pair++) {
    final finder = _expandedFinderAt(elements, first, pair);
    if (finder == null) return null;
    for (var side = 0; side < 2 && values.length < count; side++) {
      final value = _expandedValueAt(elements, first, finder, position: 2 * pair + side);
      final size = values.isEmpty && value != null ? expandedCountOf(value) : count;
      if (value == null || size == null) return null;
      count = size;
      values.add(value);
    }
    if (finder.index != kExpandedSequences[(count + 1) ~/ 2 - 2][pair]) return null;
  }
  final text = expandedTextOf(values);
  final elementCount = 3 + _characterElements * count + _finderElements * ((count + 1) ~/ 2);
  // The last element of the guard can be a space. Then the bar before it is the last one.
  final length = elementCount.isEven ? elementCount - 1 : elementCount;
  if (text == null || first + length > elements.length) return null;
  return (format: .dataBarExpanded, text: text, first: first, count: length);
}

/// Returns the first element of a [pair] of characters with a finder pattern between them.
int _pairStart(int first, int pair) => first + 1 + pair * (2 * _characterElements + _finderElements);

DataBarFinder? _expandedFinderAt(LineElements elements, int first, int pair) => dataBarFinderOn(
  elements,
  _pairStart(first, pair) + _characterElements,
  patterns: kExpandedFinders,
  isReversed: pair.isOdd,
);

int? _expandedValueAt(LineElements elements, int first, DataBarFinder finder, {required int position}) =>
    dataBarValueAt(
      elements,
      _pairStart(first, position ~/ 2) + (position.isOdd ? _characterElements + _finderElements : 0),
      finder,
      patterns: kExpandedCharacters,
      modules: kExpandedModules,
      isReversed: position.isOdd,
    );

/// Returns the finder pattern whose first element is [first], or `null` if there is none.
DataBarFinder? dataBarFinderOn(
  LineElements elements,
  int first, {
  required List<List<int>> patterns,
  bool isReversed = false,
}) {
  if (first + _finderElements > elements.length) return null;
  final module = elements.spanOf(first, _finderElements) / kDataBarFinderModules;
  DataBarFinder? best;
  var bestCost = _maxCost;
  final isBarFirst = first.isOdd;
  final bars = [for (var i = isBarFirst ? 0 : 1; i < _finderElements; i += 2) i];
  final width = bars.fold(0.0, (sum, i) => sum + elements.widthOf(first + i)) / module;
  for (final (index, pattern) in patterns.indexed) {
    final modules = bars.fold(0, (sum, i) => sum + pattern[isReversed ? _finderElements - 1 - i : i]);
    // The five elements have more bars than spaces, or the opposite, so the total width also changes.
    final gain = (width - modules) / bars.length;
    if (gain.abs() > _maxGain) continue;
    final cost = ElementMatcher(
      elements,
      gain: gain,
    ).costOf(pattern, first, modules: kDataBarFinderModules, isReversed: isReversed);
    if (cost < bestCost) (best, bestCost) = ((index: index, module: module, gain: gain), cost);
  }
  return best;
}

/// Returns the value of the character whose first element is [first], or `null` if there is none.
int? dataBarValueAt(
  LineElements elements,
  int first,
  DataBarFinder finder, {
  required List<List<int>> patterns,
  required int modules,
  required bool isReversed,
}) {
  if (first + _characterElements > elements.length) return null;
  final module = elements.spanOf(first, _characterElements) / modules;
  if ((module / finder.module - 1).abs() > _maxGrowth) return null;
  final (:index, :cost) = ElementMatcher(
    elements,
    gain: finder.gain,
  ).best(patterns, first, modules: modules, isReversed: isReversed, limit: _maxCost);
  return cost >= _maxCost ? null : index;
}
