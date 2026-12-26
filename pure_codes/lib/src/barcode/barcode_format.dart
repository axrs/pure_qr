import 'package:pure_codes/src/code_format.dart';

/// The kinds of barcode that the package can generate and read.
enum BarcodeFormat implements CodeFormat {
  /// Code 128: a text with the characters of ASCII.
  code128(quietZone: 10),

  /// GS1-128: a Code 128 that starts with the character FNC1, for example on the label of a parcel.
  ///
  /// The text has the application identifiers with no brackets. The character `\u001D` ends an element with a variable
  /// length, if another element follows it.
  gs1128(quietZone: 10),

  /// EAN-13: 13 digits. The last digit is the check digit.
  ean13(quietZone: 11),

  /// EAN-8: 8 digits. The last digit is the check digit.
  ean8(quietZone: 7),

  /// UPC-A: 12 digits. The last digit is the check digit. The bars are those of an EAN-13 that starts with 0.
  upcA(quietZone: 11),

  /// UPC-E: 8 digits, a short form of some UPC-A codes. The first digit is 0 or 1, and the last is the check digit.
  upcE(quietZone: 9),

  /// Code 39: a text with digits, capitals, the space and the characters `-.$/+%`.
  code39(quietZone: 10),

  /// Code 93: a text with the characters of ASCII, smaller than a Code 39.
  code93(quietZone: 10),

  /// ITF-14: 14 digits for a box with products. The last digit is the check digit.
  itf14(quietZone: 10),

  /// Interleaved 2 of 5: an even number of digits, with no check digit.
  ///
  /// A line through only a part of the bars can give a shorter number. Use a format with a check digit if you can.
  itf(quietZone: 10),

  /// Codabar: digits and the characters `-$:/.+` between two letters from A to D. Libraries and blood banks use it.
  codabar(quietZone: 10),

  /// GS1 DataBar Omnidirectional: the 14 digits of a GTIN, for example on fruit. The last digit is the check digit.
  dataBar(quietZone: 1),

  /// GS1 DataBar Expanded: a text with application identifiers, for example a product with its weight or its date.
  ///
  /// The text has the same form as for [gs1128].
  dataBarExpanded(quietZone: 1);

  const BarcodeFormat({required this.quietZone});

  /// The number of light modules that the code needs at the left and at the right.
  final int quietZone;
}
