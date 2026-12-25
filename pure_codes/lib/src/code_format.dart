import 'package:pure_codes/src/barcode/barcode_format.dart';

/// A kind of code that `CodeDecoder` can look for.
///
/// Look only for the kinds that you need. This removes a cause of wrong reads. A scan is also much faster without the Ring
/// Code, or without all the barcodes. The barcodes share one search, so a scan with fewer of them needs almost the same
/// time.
abstract interface class CodeFormat implements Enum {
  /// See [BarcodeFormat.code128].
  static const CodeFormat code128 = BarcodeFormat.code128;

  /// See [BarcodeFormat.gs1128].
  static const CodeFormat gs1128 = BarcodeFormat.gs1128;

  /// See [BarcodeFormat.ean13].
  static const CodeFormat ean13 = BarcodeFormat.ean13;

  /// See [BarcodeFormat.ean8].
  static const CodeFormat ean8 = BarcodeFormat.ean8;

  /// See [BarcodeFormat.upcA].
  static const CodeFormat upcA = BarcodeFormat.upcA;

  /// See [BarcodeFormat.upcE].
  static const CodeFormat upcE = BarcodeFormat.upcE;

  /// See [MatrixFormat.ring].
  static const CodeFormat ring = MatrixFormat.ring;

  /// All the barcodes.
  static const Set<CodeFormat> barcodes = {...BarcodeFormat.values};

  /// All the kinds. A later version of the package can have more of them.
  static const Set<CodeFormat> all = {...BarcodeFormat.values, ...MatrixFormat.values};

  /// Returns all the kinds that are not [disabled].
  static Set<CodeFormat> allExcept(Set<CodeFormat> disabled) => all.difference(disabled);
}

/// The kinds of 2D code.
enum MatrixFormat implements CodeFormat {
  /// The Ring Code, an experimental code of this package.
  ring,
}
