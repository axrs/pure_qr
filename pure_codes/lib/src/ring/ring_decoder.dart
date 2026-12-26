import 'package:pure_codes/src/core/image.dart';
import 'package:pure_codes/src/core/image_check.dart';
import 'package:pure_codes/src/core/result.dart';
import 'package:pure_codes/src/ring/ring_result.dart';
import 'package:pure_codes/src/ring/ring_scanner.dart';
import 'package:pure_codes/src/shared_image.dart';

/// Reads Ring Codes from the pixels of an image.
abstract final class RingDecoder {
  /// Reads all the Ring Codes in [image], or only the first one if [stopAtFirst] is `true`.
  ///
  /// The list is empty if the image has no code that the decoder can read. The decoder does not read QR codes.
  ///
  /// The result is a [CodeFailure] with [CodeFailureReason.invalidImage] if the data of the image is too short, and with
  /// [CodeFailureReason.imageTooSmall] if the image is too small.
  static CodeResult<List<RingResult>> decode(CodeImage image, {bool stopAtFirst = false}) {
    if (failureOfImage<List<RingResult>>(image) case final failure?) return failure;
    final results = RingScanner().scan(SharedImage(image));
    return CodeSuccess([...stopAtFirst ? results.take(1) : results]);
  }
}
