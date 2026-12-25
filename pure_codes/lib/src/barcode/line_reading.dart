import 'package:pure_codes/src/barcode/barcode_format.dart';

/// A code that a reader found on one line. The elements of the code start at `first`, and `count` is their number.
typedef LineReading = ({BarcodeFormat format, String text, int first, int count});
