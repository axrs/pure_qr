import 'package:pure_codes/src/core/image.dart';
import 'package:pure_codes/src/core/image_check.dart';
import 'package:pure_codes/src/core/result.dart';
import 'package:pure_codes/src/pdf417/pdf417_result.dart';
import 'package:pure_codes/src/pdf417/pdf417_scanner.dart';
import 'package:pure_codes/src/shared_image.dart';

/// Reads PDF417 codes from the pixels of an image.
abstract final class Pdf417Decoder {
  /// Reads all the PDF417 codes in [image], or only the first one if [stopAtFirst] is `true`.
  ///
  /// The list is empty if the image has no code that the decoder can read. The result is a [CodeFailure] with
  /// [CodeFailureReason.invalidImage] if the data of the image is too short, and with
  /// [CodeFailureReason.imageTooSmall] if the image is too small.
  static CodeResult<List<Pdf417Result>> decode(CodeImage image, {bool stopAtFirst = false}) {
    if (failureOfImage<List<Pdf417Result>>(image) case final failure?) return failure;
    final codes = Pdf417Scanner().scan(SharedImage(image));
    return CodeSuccess([...stopAtFirst ? codes.take(1) : codes]);
  }
}
