import 'package:pure_codes/src/barcode/data_bar_table.dart';

/// The number of values of the right half, and the number of values of a character in the middle.
const _rightValues = 4537077;
const _insideValues = 1597;

/// The number of possible sums for the check. The two finder patterns show the sum.
const _checkValues = 79;

/// Returns the widths of a GS1 DataBar Omnidirectional from the first bar to the last bar.
///
/// The [digits] are the 14 digits of a GTIN. The check digit is not in the code.
List<int> dataBarWidthsOf(String digits) {
  final number = int.parse(digits.substring(0, 13));
  final characters = [
    for (final half in [number ~/ _rightValues, number % _rightValues]) ...[
      kDataBarOutside[half ~/ _insideValues],
      kDataBarInside[half % _insideValues],
    ],
  ];
  final (:left, :right) = _findersOf(characters);
  final [outerLeft, innerLeft, outerRight, innerRight] = characters;
  final start = [...outerLeft, ...kDataBarFinders[left], ...innerLeft.reversed];
  final end = [...innerRight, ...kDataBarFinders[right].reversed, ...outerRight.reversed];
  // The first space of the guard is a part of the light area.
  return [1, ...start, ...end, 1, 1];
}

/// Returns the positions of the finder patterns for the [characters]: outer left, inner left, outer right, inner right.
({int left, int right}) _findersOf(List<List<int>> characters) {
  var sum = 0;
  for (final (i, widths) in characters.indexed) {
    sum += dataBarSumOf(widths, start: 8 * i, modulus: _checkValues);
  }
  var check = sum % _checkValues;
  // Two pairs of finder patterns are not permitted.
  if (check >= 8) check++;
  if (check >= 72) check++;
  return (left: check ~/ 9, right: check % 9);
}

/// Returns the 14 digits of a GTIN from the [values] of the characters: outer left, inner left, outer right, inner right.
///
/// Returns `null` if the finder patterns [left] and [right] do not agree with the values.
String? dataBarDigitsOf(List<int> values, {required int left, required int right}) {
  final finders = _findersOf([
    for (final (i, value) in values.indexed) (i.isEven ? kDataBarOutside : kDataBarInside)[value],
  ]);
  if (finders != (left: left, right: right)) return null;
  final [a, b, c, d] = values;
  final number = (a * _insideValues + b) * _rightValues + c * _insideValues + d;
  if (number >= 10000000000000) return null;
  return withGtinCheck('$number'.padLeft(13, '0'));
}

/// Returns the 13 [digits] of a GTIN with the check digit after them.
String withGtinCheck(String digits) {
  var sum = 0;
  for (var i = 0; i < digits.length; i++) {
    sum += int.parse(digits[i]) * (i.isEven ? 3 : 1);
  }
  return '$digits${(10 - sum % 10) % 10}';
}
