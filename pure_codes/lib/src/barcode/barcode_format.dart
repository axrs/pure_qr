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
  dataBarExpanded(quietZone: 1),

  /// GS1 DataBar Stacked: a [dataBar] in two rows, for example on fruit.
  ///
  /// With a height of 30 modules or more, it is the Stacked Omnidirectional, which a scanner can read at each angle. A
  /// smaller height gives the small form, for which the code must be almost straight.
  dataBarStacked(quietZone: 1),

  /// GS1 DataBar Expanded Stacked: a [dataBarExpanded] with 4 characters in each row.
  dataBarExpandedStacked(quietZone: 1),

  /// Pharmacode with one track: a number from 3 to 131070, on the packages of medicines.
  ///
  /// It has no check and no start. **A decoder looks for it only if you ask for it.** Other printed lines can look
  /// the same. The decoder reads it from left to right, or from top to bottom, and needs 4 bars: a number of 15 or more.
  pharmacode(quietZone: 12);

  const BarcodeFormat({required this.quietZone});

  /// All the formats that a decoder can recognize with safety: all of them without [pharmacode].
  static const Set<BarcodeFormat> defaults = {
    code128, gs1128, ean13, ean8, upcA, upcE, code39, code93, itf14, itf, codabar, //
    dataBar, dataBarExpanded, dataBarStacked, dataBarExpandedStacked,
  };

  /// The number of light modules that the code needs at the left and at the right.
  final int quietZone;
}
