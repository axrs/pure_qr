import 'dart:math' as math;

import 'package:pure_codes/src/barcode/barcode_format.dart';
import 'package:pure_codes/src/barcode/ean_encoder.dart';
import 'package:pure_codes/src/barcode/ean_table.dart';
import 'package:pure_codes/src/barcode/element_matcher.dart';
import 'package:pure_codes/src/barcode/line_elements.dart';
import 'package:pure_codes/src/barcode/line_reading.dart';

/// The smallest light area before and after a code, in modules.
const _minQuiet = 5;

/// The largest difference of a digit, and of an element of a guard. See [ElementMatcher.best].
const _maxCost = 0.7;
const _maxGuardDifference = 0.6;

/// The largest part by which the size of a digit differs from the average.
const _maxGrowth = 0.3;

const _digitElements = 4;
const _digitModules = 7;

/// The patterns of the set A, and then those of the set B.
final List<List<int>> _bothSets = [...kEanWidths, for (final widths in kEanWidths) widths.reversed.toList()];

/// The parts of a format. `left` and `right` are the numbers of digits on the two sides of the guard in the middle.
/// `middle` and `end` are the numbers of elements in that guard and in the last guard.
typedef _Shape = ({BarcodeFormat format, int left, int middle, int right, int end});

const _shapes = <_Shape>[
  (format: .ean13, left: 6, middle: 5, right: 6, end: 3),
  (format: .ean8, left: 4, middle: 5, right: 4, end: 3),
  (format: .upcE, left: 6, middle: 0, right: 0, end: 6),
];

/// Reads the EAN or UPC code whose first bar is the element [first]. Returns `null` if there is no code that is correct.
///
/// The function looks only for the [formats]. A UPC-A gives an EAN-13 that starts with 0.
LineReading? readEan(LineElements elements, int first, {required Set<BarcodeFormat> formats}) {
  for (final shape in _shapes) {
    if (!formats.contains(shape.format)) continue;
    final count = 3 + shape.middle + shape.end + _digitElements * (shape.left + shape.right);
    if (first + count > elements.length) continue;
    final digits = _read(elements, first, shape: shape, count: count);
    if (digits != null) return (format: shape.format, text: digits, first: first, count: count);
  }
  return null;
}

String? _read(LineElements elements, int first, {required _Shape shape, required int count}) {
  final modules = 3 + shape.middle + shape.end + _digitModules * (shape.left + shape.right);
  final module = elements.spanOf(first, count) / modules;
  if (!_hasQuiet(elements, first, count: count, module: module)) return null;
  final middle = first + 3 + _digitElements * shape.left;
  final guards = [
    for (var i = 0; i < 3; i++) first + i,
    for (var i = 0; i < shape.middle; i++) middle + i,
    for (var i = shape.end; i > 0; i--) first + count - i,
  ];
  final gain = _gainOf(elements, guards, module: module);
  if (gain == null) return null;
  final matcher = ElementMatcher(elements, gain: gain);
  final left = _digits(matcher, first + 3, count: shape.left, module: module, patterns: _bothSets);
  final right = _digits(matcher, middle + shape.middle, count: shape.right, module: module, patterns: kEanWidths);
  return left == null || right == null ? null : _textOf(shape.format, left, right);
}

bool _hasQuiet(LineElements elements, int first, {required int count, required double module}) {
  final end = first + count;
  // A code that ends at the side of the image can have more bars outside it.
  if (end == elements.length) return false;
  return elements.widthOf(first - 1) >= _minQuiet * module && elements.widthOf(end) >= _minQuiet * module;
}

/// Returns the width that the ink adds to a bar, from the [guards], whose elements all have one module.
///
/// Returns `null` if the elements are not those of a guard.
double? _gainOf(LineElements elements, List<int> guards, {required double module}) {
  var (bars, barCount, spaces) = (0.0, 0, 0.0);
  for (final i in guards) {
    final width = elements.widthOf(i) / module;
    if (i.isOdd) barCount++;
    i.isOdd ? bars += width : spaces += width;
  }
  final gain = (bars / barCount - spaces / (guards.length - barCount)) / 2;
  final isGuard = guards.every((i) {
    return (elements.widthOf(i) / module - 1 - (i.isOdd ? gain : -gain)).abs() <= _maxGuardDifference;
  });
  return isGuard && gain.abs() <= 0.6 ? gain : null;
}

/// Returns the position in [patterns] of each digit from the element [first].
List<int>? _digits(
  ElementMatcher matcher,
  int first, {
  required int count,
  required double module,
  required List<List<int>> patterns,
}) {
  final digits = <int>[];
  for (var i = first; digits.length < count; i += _digitElements) {
    final growth = matcher.elements.spanOf(i, _digitElements) / _digitModules / module - 1;
    final (:index, :cost) = matcher.best(patterns, i, modules: _digitModules, limit: 2 * _maxCost);
    if (math.max(growth.abs() / _maxGrowth, cost / _maxCost) > 1) return null;
    digits.add(index);
  }
  return digits;
}

/// Returns the digits with the ones that the sets give, or `null` if the sets or the check digit are not correct.
String? _textOf(BarcodeFormat format, List<int> left, List<int> right) {
  final sets = left.map((index) => index < 10 ? 'A' : 'B').join();
  final digits = [...left.map((index) => index % 10), ...right].join();
  final text = switch (format) {
    .ean8 when sets == 'AAAA' => digits,
    .ean13 when kEan13Sets.contains(sets) => '${kEan13Sets.indexOf(sets)}$digits',
    .upcE when kUpcESets.contains(sets) => '0$digits${kUpcESets.indexOf(sets)}',
    .upcE when kUpcESets.contains(oppositeSets(sets)) => '1$digits${kUpcESets.indexOf(oppositeSets(sets))}',
    _ => null,
  };
  return text == null ? null : eanDigitsOf(text, format);
}
