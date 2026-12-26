import 'package:pure_codes/src/barcode/barcode_format.dart';
import 'package:pure_codes/src/barcode/barcode_symbol.dart';
import 'package:pure_codes/src/barcode/code128_encoder.dart';
import 'package:pure_codes/src/barcode/code93_encoder.dart';
import 'package:pure_codes/src/barcode/data_bar_expanded.dart';
import 'package:pure_codes/src/barcode/data_bar_omni.dart';
import 'package:pure_codes/src/barcode/ean_encoder.dart';
import 'package:pure_codes/src/barcode/pharmacode.dart';
import 'package:pure_codes/src/barcode/two_width_encoder.dart';
import 'package:pure_codes/src/core/result.dart';

/// Encodes [text] into a barcode of the kind [format].
///
/// For the EAN and UPC formats, the text has only digits. The last digit is the check digit. If the text does not have
/// it, the function adds it.
///
/// The other formats:
///
/// - ITF-14, GS1 DataBar and GS1 DataBar Stacked have 13 digits and a check digit, as the EAN formats.
/// - A Pharmacode is a number from 3 to 131070.
/// - An Interleaved 2 of 5 with an odd number of digits gets a 0 before the first one.
/// - A Codabar without the letters A to D at its ends gets an A at the two ends.
///
/// The result is a [CodeFailure] with [CodeFailureReason.unsupportedText] if the format cannot hold the text. The
/// cause can be a character, the number of digits, a wrong check digit, or an empty text.
CodeResult<BarcodeSymbol> encodeBarcode({required String text, required BarcodeFormat format}) => switch (format) {
  .code128 || .gs1128 => _encodeCode128(text, format),
  .ean13 || .ean8 || .upcA || .upcE => _encodeEan(text, format),
  .itf14 => _symbolOf(.itf14, eanDigitsOf(text, .itf14), itfWidthsOf),
  .itf => _symbolOf(.itf, _evenDigitsOf(text), itfWidthsOf),
  .code39 => _symbolOf(.code39, text, code39WidthsOf),
  .code93 => _symbolOf(.code93, text, code93WidthsOf),
  .codabar => _symbolOf(.codabar, codabarTextOf(text), codabarWidthsOf),
  .pharmacode => _symbolOf(.pharmacode, text, pharmacodeWidthsOf),
  .dataBar => _symbolOf(.dataBar, eanDigitsOf(text, .itf14), dataBarWidthsOf),
  .dataBarStacked => _symbolOf(.dataBarStacked, eanDigitsOf(text, .itf14), dataBarWidthsOf),
  .dataBarExpanded || .dataBarExpandedStacked => _symbolOf(format, text, expandedWidthsOf),
};

/// Returns the code for [text], or a failure if the text is `null` or has no widths.
CodeResult<BarcodeSymbol> _symbolOf(BarcodeFormat format, String? text, List<int>? Function(String text) widthsOf) {
  final widths = text == null ? null : widthsOf(text);
  if (text == null || widths == null) {
    return CodeFailure(.unsupportedText, 'the format ${format.name} cannot hold the text');
  }
  return CodeSuccess(BarcodeSymbol(format: format, text: text, widths: widths));
}

String? _evenDigitsOf(String text) {
  if (!RegExp(r'^[0-9]+$').hasMatch(text)) return null;
  return text.length.isEven ? text : '0$text';
}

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
