import 'package:pure_codes/src/barcode/barcode_format.dart';
import 'package:pure_codes/src/core/image_point.dart';
import 'package:pure_codes/src/scanned_code.dart';

/// A barcode that the decoder read.
final class BarcodeResult implements ScannedCode {
  /// Creates a result.
  const BarcodeResult({required this.format, required this.text, required this.corners, required this.lines});

  /// The kind of barcode.
  @override
  final BarcodeFormat format;

  /// The text of the code, with its check digit if the format has one.
  @override
  final String text;

  /// The corners of the area that the decoder read: top left, top right, bottom right and bottom left of the upright
  /// code. The bars can continue above and below it.
  @override
  final List<ImagePoint> corners;

  /// The number of lines through the code that gave this text.
  final int lines;

  @override
  String toString() => 'BarcodeResult(format: ${format.name}, text: $text, lines: $lines, corners: $corners)';
}
