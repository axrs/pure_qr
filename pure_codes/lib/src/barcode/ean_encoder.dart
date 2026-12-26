import 'package:pure_codes/src/barcode/barcode_format.dart';
import 'package:pure_codes/src/barcode/ean_table.dart';

const _guard = [1, 1, 1];
const _middle = [1, 1, 1, 1, 1];
const _upcEEnd = [1, 1, 1, 1, 1, 1];

/// The number of digits of each format, with the check digit.
int _lengthOf(BarcodeFormat format) => switch (format) {
  .itf14 => 14,
  .ean13 => 13,
  .upcA => 12,
  _ => 8,
};

/// Returns [text] with its check digit, or `null` if it is not a number for [format].
///
/// The function adds the check digit if the text does not have one. A check digit that is wrong gives `null`.
String? eanDigitsOf(String text, BarcodeFormat format) {
  final length = _lengthOf(format);
  if (!RegExp(r'^[0-9]+$').hasMatch(text) || text.length < length - 1 || text.length > length) return null;
  final digits = text.substring(0, length - 1);
  if (format == .upcE && digits.codeUnitAt(0) > 0x31) return null;
  final full = '$digits${eanCheckOf(format == .upcE ? upcADigitsOf(digits) : digits)}';
  return full.startsWith(text) ? full : null;
}

/// Returns the widths of the bars and the spaces for the [digits] from [eanDigitsOf].
List<int> eanWidthsOf(String digits, BarcodeFormat format) => switch (format) {
  .upcA => eanWidthsOf('0$digits', .ean13),
  .upcE => [..._guard, ..._left(digits.substring(1, 7), upcESetsOf(digits)), ..._upcEEnd],
  .ean8 => [..._guard, ..._left(digits.substring(0, 4), 'AAAA'), ..._middle, ..._right(digits.substring(4)), ..._guard],
  _ => [
    ..._guard,
    ..._left(digits.substring(1, 7), kEan13Sets[int.parse(digits[0])]),
    ..._middle,
    ..._right(digits.substring(7)),
    ..._guard,
  ],
};

/// Returns the sets of a UPC-E with 8 [digits].
String upcESetsOf(String digits) {
  final sets = kUpcESets[int.parse(digits[7])];
  return digits[0] == '0' ? sets : oppositeSets(sets);
}

List<int> _left(String digits, String sets) => [
  for (var i = 0; i < digits.length; i++)
    ...sets[i] == 'A' ? kEanWidths[int.parse(digits[i])] : kEanWidths[int.parse(digits[i])].reversed,
];

List<int> _right(String digits) => [for (final digit in digits.split('')) ...kEanWidths[int.parse(digit)]];
