import 'package:pure_codes/src/core/result.dart';
import 'package:pure_codes/src/maxicode/maxi_code_carrier.dart';
import 'package:pure_codes/src/maxicode/maxi_code_layout.dart';
import 'package:pure_codes/src/maxicode/maxi_code_symbol.dart';
import 'package:pure_codes/src/maxicode/maxi_code_text_encoder.dart';
import 'package:pure_codes/src/maxicode/maxi_code_words.dart';

/// Encodes [text] into a MaxiCode, as on a parcel of UPS.
///
/// A MaxiCode has only one size, with space for approximately 93 capitals or 138 digits. With the [carrier], the code
/// also has the postal code, the country and the service of a parcel, and 9 characters less.
///
/// If [isStrong] is `true`, a decoder can repair more damage, and the code has 16 characters less. A code with a
/// [carrier] cannot be strong.
///
/// The result can be a [CodeFailure]:
///
/// - [CodeFailureReason.textTooLong]: the text does not fit.
/// - [CodeFailureReason.unsupportedText]: the text is empty and there is no carrier.
/// - [CodeFailureReason.invalidOptions]: a value of the carrier is not permitted, or a code with a carrier is strong.
CodeResult<MaxiCodeSymbol> encodeMaxiCode({required String text, MaxiCodeCarrier? carrier, bool isStrong = false}) {
  if (text.isEmpty && carrier == null) return const CodeFailure(.unsupportedText, 'the text is empty');
  final inner = carrier == null ? <int>[if (isStrong) 5 else 4] : wordsOfCarrier(carrier);
  if (inner == null) return const CodeFailure(.invalidOptions, 'a value of the carrier is not permitted');
  if (carrier != null && isStrong) return const CodeFailure(.invalidOptions, 'a code with a carrier cannot be strong');
  final mode = inner.first & 15;
  final count = kMaxiInnerWords + outerDataOf(mode) - inner.length;
  final words = maxiWordsOf(text, count: count);
  if (words == null) return const CodeFailure(.textTooLong, 'the text does not fit in a MaxiCode');
  final all = allWordsOf([...inner, ...words], mode: mode);
  return CodeSuccess(
    MaxiCodeSymbol([
      for (final bit in kMaxiBits) bit == kMaxiDark || (bit >= 0 && (all[bit ~/ 6] >> (5 - bit % 6)).isOdd),
    ]),
  );
}
