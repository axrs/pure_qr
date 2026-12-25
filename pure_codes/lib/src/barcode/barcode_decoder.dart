import 'package:pure_codes/src/barcode/barcode_format.dart';
import 'package:pure_codes/src/barcode/barcode_result.dart';
import 'package:pure_codes/src/barcode/barcode_scanner.dart';
import 'package:pure_codes/src/core/image.dart';
import 'package:pure_codes/src/core/image_check.dart';
import 'package:pure_codes/src/core/result.dart';

/// Reads barcodes from the pixels of an image.
abstract final class BarcodeDecoder {
  /// Reads all the barcodes in [image], or only the first one if [stopAtFirst] is `true`.
  ///
  /// The code can have each direction. The decoder looks only for the [formats], or for all of them if [formats] is
  /// `null`. Fewer formats give less time and fewer possible errors.
  ///
  /// A UPC-A and an EAN-13 that starts with 0 have the same bars. The result is a UPC-A if [formats] has it.
  ///
  /// The list is empty if the image has no code that the decoder can read. The result is a [CodeFailure] with
  /// [CodeFailureReason.invalidImage] if the data of the image is too short, and with
  /// [CodeFailureReason.imageTooSmall] if the image is too small.
  static CodeResult<List<BarcodeResult>> decode(
    CodeImage image, {
    Set<BarcodeFormat>? formats,
    bool stopAtFirst = false,
  }) {
    if (failureOfImage<List<BarcodeResult>>(image) case final failure?) return failure;
    final results = BarcodeScanner(formats ?? BarcodeFormat.values.toSet()).scan(image, stopAtFirst: stopAtFirst);
    return CodeSuccess(stopAtFirst ? results.take(1).toList() : results);
  }
}
