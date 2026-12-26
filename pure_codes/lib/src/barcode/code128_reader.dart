import 'package:pure_codes/src/barcode/barcode_format.dart';
import 'package:pure_codes/src/barcode/code128_encoder.dart';
import 'package:pure_codes/src/barcode/code128_table.dart';
import 'package:pure_codes/src/barcode/element_matcher.dart';
import 'package:pure_codes/src/barcode/line_elements.dart';
import 'package:pure_codes/src/barcode/line_reading.dart';

/// The number of elements and of modules in a symbol.
const _elements = 6;
const _modules = 11;

/// The smallest light area before and after a code, in modules. The standard gives 10, but many labels have less.
const _minQuiet = 5;

/// The largest difference of a symbol. See [ElementMatcher.best].
const _maxCost = 1.2;

/// The largest width that the ink adds to a bar or removes from it, in modules.
const _maxGain = 0.6;

/// The largest part by which the size of a symbol differs from the size of the symbol before it.
const _maxGrowth = 0.25;

/// Reads the Code 128 whose first bar is the element [first]. Returns `null` if there is no code that is correct.
LineReading? readCode128(LineElements elements, int first) {
  final start = _startAt(elements, first);
  if (start == null) return null;
  final values = _valuesFrom(ElementMatcher(elements, gain: start.gain), first, startValue: start.value);
  if (values == null || values.length < 3) return null;
  final check = values.removeLast();
  if (check != code128CheckOf(values)) return null;
  final text = _textOf(values);
  if (text == null || text.isEmpty) return null;
  final BarcodeFormat format = values[1] == kCode128Fnc1 ? .gs1128 : .code128;
  return (format: format, text: text, first: first, count: (values.length + 1) * _elements + kCode128Stop.length);
}

/// Returns the start symbol at [first], and the width that the ink adds to its bars.
({int value, double gain})? _startAt(LineElements elements, int first) {
  if (first + 3 * _elements + kCode128Stop.length > elements.length) return null;
  final module = elements.spanOf(first, _elements) / _modules;
  if (elements.widthOf(first - 1) < _minQuiet * module) return null;
  final bars = (elements.widthOf(first) + elements.widthOf(first + 2) + elements.widthOf(first + 4)) / module;
  ({int value, double gain, double cost})? best;
  for (var value = kCode128StartA; value < kCode128Widths.length; value++) {
    final widths = kCode128Widths[value];
    final gain = (bars - widths[0] - widths[2] - widths[4]) / 3;
    final cost = ElementMatcher(elements, gain: gain).costOf(widths, first, modules: _modules);
    if (gain.abs() > _maxGain || cost > (best?.cost ?? _maxCost)) continue;
    best = (value: value, gain: gain, cost: cost);
  }
  return best == null ? null : (value: best.value, gain: best.gain);
}

/// Returns the symbols from the start symbol to the check symbol. Returns `null` if there is no stop symbol.
List<int>? _valuesFrom(ElementMatcher matcher, int first, {required int startValue}) {
  final elements = matcher.elements;
  final values = [startValue];
  var size = elements.spanOf(first, _elements);
  for (var i = first + _elements; i + kCode128Stop.length <= elements.length; i += _elements) {
    if (_isStop(matcher, i, size: size)) return values;
    final next = elements.spanOf(i, _elements);
    if ((next / size - 1).abs() > _maxGrowth) return null;
    final (:index, :cost) = matcher.best(kCode128Widths, i, modules: _modules, limit: 2 * _maxCost);
    if (cost > _maxCost || index >= kCode128StartA) return null;
    values.add(index);
    size = next;
  }
  return null;
}

bool _isStop(ElementMatcher matcher, int first, {required double size}) {
  final ElementMatcher(:elements) = matcher;
  final module = elements.spanOf(first, _elements) / _modules;
  if ((module * _modules / size - 1).abs() > _maxGrowth) return false;
  final end = first + kCode128Stop.length;
  if (end == elements.length || elements.widthOf(end) < _minQuiet * module) return false;
  final cost = matcher.costOf(kCode128Stop, first, modules: 13);
  return cost <= _maxCost && cost < matcher.best(kCode128Widths, first, modules: _modules, limit: 2 * _maxCost).cost;
}

/// Returns the text of the [values], without the check symbol.
///
/// Returns `null` for the symbols that this reader does not know: FNC2, FNC3 and FNC4.
String? _textOf(List<int> values) {
  final text = StringBuffer();
  var set = Code128Set.values[values.first - kCode128StartA];
  Code128Set? shifted;
  for (final (i, value) in values.indexed.skip(1)) {
    final current = shifted ?? set;
    shifted = null;
    if (current.textOf(value) case final part?) {
      text.write(part);
    } else if (value == kCode128Fnc1) {
      if (i > 1) text.write(kGroupSeparator);
    } else if (value == kCode128Shift && current != .c) {
      shifted = current == .a ? .b : .a;
    } else {
      final next = Code128Set.values.where((other) => other != current && other.switchValue == value).firstOrNull;
      if (next == null) return null;
      set = next;
    }
  }
  return '$text';
}
