import 'package:pure_codes/src/core/image.dart';
import 'package:pure_codes/src/core/image_check.dart';
import 'package:pure_codes/src/core/result.dart';
import 'package:pure_codes/src/maxicode/maxi_code_result.dart';
import 'package:pure_codes/src/maxicode/maxi_code_scanner.dart';
import 'package:pure_codes/src/shared_image.dart';

/// Reads MaxiCodes from the pixels of an image.
abstract final class MaxiCodeDecoder {
  /// Reads all the MaxiCodes in [image], or only the first one if [stopAtFirst] is `true`.
  ///
  /// The list is empty if the image has no code that the decoder can read. The result is a [CodeFailure] with
  /// [CodeFailureReason.invalidImage] if the data of the image is too short, and with
  /// [CodeFailureReason.imageTooSmall] if the image is too small.
  static CodeResult<List<MaxiCodeResult>> decode(CodeImage image, {bool stopAtFirst = false}) {
    if (failureOfImage<List<MaxiCodeResult>>(image) case final failure?) return failure;
    final codes = MaxiCodeScanner().scan(SharedImage(image));
    return CodeSuccess([...stopAtFirst ? codes.take(1) : codes]);
  }
}
