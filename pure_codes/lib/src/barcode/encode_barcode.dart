import 'package:pure_codes/src/barcode/barcode_format.dart';
import 'package:pure_codes/src/barcode/barcode_symbol.dart';
import 'package:pure_codes/src/barcode/code128_encoder.dart';
import 'package:pure_codes/src/barcode/ean_encoder.dart';
import 'package:pure_codes/src/core/result.dart';

/// Encodes [text] into a barcode of the kind [format].
///
/// For the EAN and UPC formats, the text has only digits. The last digit is the check digit. If the text does not have
/// it, the function adds it.
///
/// The result is a [CodeFailure] with [CodeFailureReason.unsupportedText] if the format cannot hold the text. The
/// cause can be a character, the number of digits, a wrong check digit, or an empty text.
CodeResult<BarcodeSymbol> encodeBarcode({required String text, required BarcodeFormat format}) => switch (format) {
  .code128 || .gs1128 => _encodeCode128(text, format),
  .ean13 || .ean8 || .upcA || .upcE => _encodeEan(text, format),
};

CodeResult<BarcodeSymbol> _encodeCode128(String text, BarcodeFormat format) {
  final widths = code128WidthsOf(text, isGs1: format == .gs1128);
  if (widths == null) return const CodeFailure(.unsupportedText, 'the text is empty, or has a character not in ASCII');
  return CodeSuccess(BarcodeSymbol(format: format, text: text, widths: widths));
}

CodeResult<BarcodeSymbol> _encodeEan(String text, BarcodeFormat format) {
  final digits = eanDigitsOf(text, format);
  if (digits == null) return CodeFailure(.unsupportedText, 'the text is not a number for the format ${format.name}');
  return CodeSuccess(BarcodeSymbol(format: format, text: digits, widths: eanWidthsOf(digits, format)));
}
