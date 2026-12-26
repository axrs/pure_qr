import 'dart:math' as math;

import 'package:pure_codes/src/barcode/ean_table.dart';
import 'package:pure_codes/src/barcode/line_elements.dart';
import 'package:pure_codes/src/barcode/line_reading.dart';
import 'package:pure_codes/src/barcode/two_width_table.dart';

/// The smallest light area before and after a code, in modules.
const _minQuiet = 5;

/// The number of elements of the start, of two digits, and of the end.
const _start = 4;
const _pair = 10;
const _end = 3;

/// The smallest number of digits. A shorter code has no protection from errors.
const _minDigits = 6;

/// The smallest width of a wide element, in comparison with each thin element of the same digit.
const _minRatio = 1.35;

/// The limits of the average width of the wide elements, in comparison with the thin ones.
const _minAverageRatio = 1.5;
const _maxAverageRatio = 5;

/// The largest difference from the average, as a part of the difference between a wide and a thin element.
const _maxDifference = 0.4;

/// The largest part by which the size of two digits differs from the size of the two digits before them.
const _maxGrowth = 0.25;

/// Reads the Interleaved 2 of 5 whose first bar is the element [first]. Returns `null` if there is no code.
///
/// A code with 14 digits and a correct check digit is an ITF-14.
LineReading? readItf(LineElements elements, int first) {
  if (first + _start + 3 * _pair + _end >= elements.length) return null;
  // The start has 4 thin elements. Two digits have 4 wide elements and 6 thin ones.
  final module = elements.spanOf(first, _start) / _start;
  if (elements.widthOf(first - 1) < _minQuiet * module) return null;
  for (var i = 0; i < _start; i++) {
    if ((elements.widthOf(first + i) / module - 1).abs() > 0.6) return null;
  }
  final digits = _digitsFrom(elements, first + _start, module: module);
  if (digits == null || digits.length < _minDigits || !_isEven(elements, first + _start, digits: digits)) return null;
  final hasCheck = digits.length == 14 && digits.endsWith('${eanCheckOf(digits.substring(0, 13))}');
  final count = _start + digits.length ~/ 2 * _pair + _end;
  return (format: hasCheck ? .itf14 : .itf, text: digits, first: first, count: count);
}

String? _digitsFrom(LineElements elements, int first, {required double module}) {
  final digits = StringBuffer();
  var size = elements.spanOf(first, _pair);
  if (size < 11 * module || size > 23 * module) return null;
  for (var i = first; i + _end < elements.length; i += _pair) {
    if (_isEnd(elements, i, module: size / _pair / 1.8)) return '$digits';
    if (i + _pair + _end >= elements.length) return null;
    final next = elements.spanOf(i, _pair);
    final (bars, spaces) = (_digitAt(elements, i), _digitAt(elements, i + 1));
    if (bars == null || spaces == null || (next / size - 1).abs() > _maxGrowth) return null;
    digits.write('$bars$spaces');
    size = next;
  }
  return null;
}

/// Returns `true` if all the wide elements have almost the same width, and all the thin ones also.
///
/// Other barcodes have elements with 3 or 4 different widths, but some parts of them can look like digits.
bool _isEven(LineElements elements, int first, {required String digits}) {
  for (final color in const [0, 1]) {
    final (thin, wide) = (<double>[], <double>[]);
    for (var i = color; i < digits.length; i += 2) {
      final start = first + i ~/ 2 * _pair;
      // The code can become smaller from one end to the other, so compare with the size of the two digits.
      final size = elements.spanOf(start, _pair);
      for (final (k, isWide) in kItfPatterns[int.parse(digits[i])].indexed) {
        (isWide ? wide : thin).add(elements.widthOf(start + color + 2 * k) / size);
      }
    }
    final (low, high) = (_averageOf(thin), _averageOf(wide));
    if (high < _minAverageRatio * low || high > _maxAverageRatio * low) return false;
    final limit = _maxDifference * (high - low);
    if (thin.any((width) => (width - low).abs() > limit)) return false;
    if (wide.any((width) => (width - high).abs() > limit)) return false;
  }
  return true;
}

double _averageOf(List<double> values) => values.fold(0.0, (sum, value) => sum + value) / values.length;

/// Returns the digit in the 5 bars or spaces from the element [first]. The two widest of them are the wide elements.
int? _digitAt(LineElements elements, int first) {
  final widths = [for (var i = 0; i < 5; i++) elements.widthOf(first + 2 * i)];
  final sorted = [...widths]..sort();
  if (sorted[3] < _minRatio * sorted[2]) return null;
  final digit = kItfPatterns.indexWhere((pattern) {
    return pattern.indexed.every((entry) => entry.$2 == widths[entry.$1] >= sorted[3]);
  });
  return digit < 0 ? null : digit;
}

/// Returns `true` if a wide bar, a thin space, a thin bar and the quiet zone start at the element [first].
bool _isEnd(LineElements elements, int first, {required double module}) {
  final (wide, space, bar) = (elements.widthOf(first), elements.widthOf(first + 1), elements.widthOf(first + 2));
  return elements.widthOf(first + _end) >= _minQuiet * module &&
      wide >= _minRatio * bar &&
      math.max(space, bar) <= 2 * module &&
      wide <= 5 * module;
}
