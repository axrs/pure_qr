import 'package:pure_codes/src/barcode/code93_table.dart';
import 'package:pure_codes/src/barcode/element_matcher.dart';
import 'package:pure_codes/src/barcode/line_elements.dart';
import 'package:pure_codes/src/barcode/line_reading.dart';

/// The number of elements of a character.
const _elements = 6;

/// The smallest light area before and after a code, in modules.
const _minQuiet = 5;

/// The largest difference of a character. See [ElementMatcher.best].
const _maxCost = 1.0;

/// The largest width that the ink adds to a bar or removes from it, in modules.
const _maxGain = 0.6;

/// The largest part by which the size of a character differs from the size of the character before it.
const _maxGrowth = 0.25;

/// Reads the Code 93 whose first bar is the element [first]. Returns `null` if there is no code that is correct.
LineReading? readCode93(LineElements elements, int first) {
  if (first + 5 * _elements + 1 >= elements.length) return null;
  final module = elements.spanOf(first, _elements) / kCode93Modules;
  if (elements.widthOf(first - 1) < _minQuiet * module) return null;
  // The three bars of the start have 6 modules.
  final bars = elements.widthOf(first) + elements.widthOf(first + 2) + elements.widthOf(first + 4);
  final gain = (bars / module - 6) / 3;
  final matcher = ElementMatcher(elements, gain: gain);
  if (gain.abs() > _maxGain || !_isGuard(matcher, first)) return null;
  final values = _valuesFrom(matcher, first + _elements, size: module * kCode93Modules);
  if (values == null || values.length < 3) return null;
  final data = values.sublist(0, values.length - 2);
  final [c, k] = code93ChecksOf(data);
  if (values[values.length - 2] != c || values.last != k) return null;
  final text = code93TextOf(data);
  return text == null ? null : (format: .code93, text: text, first: first, count: (values.length + 2) * _elements + 1);
}

bool _isGuard(ElementMatcher matcher, int first) =>
    matcher.costOf(kCode93Guard, first, modules: kCode93Modules) <= _maxCost;

/// Returns the values from the element [first] to the end. Returns `null` if there is no end.
List<int>? _valuesFrom(ElementMatcher matcher, int first, {required double size}) {
  final elements = matcher.elements;
  final values = <int>[];
  var before = size;
  for (var i = first; i + _elements + 1 < elements.length; i += _elements) {
    final next = elements.spanOf(i, _elements);
    if ((next / before - 1).abs() > _maxGrowth) return null;
    final (:index, :cost) = matcher.best(kCode93Widths, i, modules: kCode93Modules, limit: 2 * _maxCost);
    if (matcher.costOf(kCode93Guard, i, modules: kCode93Modules) < cost) {
      final quiet = elements.widthOf(i + _elements + 1);
      return _isGuard(matcher, i) && quiet >= _minQuiet * next / kCode93Modules ? values : null;
    }
    if (cost > _maxCost) return null;
    values.add(index);
    before = next;
  }
  return null;
}
