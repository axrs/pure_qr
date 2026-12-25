import 'package:pure_qr/src/image.dart';
import 'package:pure_qr/src/image_check.dart';
import 'package:pure_qr/src/result.dart';
import 'package:pure_qr/src/ring/ring_result.dart';
import 'package:pure_qr/src/ring/ring_scanner.dart';

/// Reads Ring Codes from the pixels of an image.
abstract final class RingDecoder {
  /// Reads all the Ring Codes in [image], or only the first one if [stopAtFirst] is `true`.
  ///
  /// The list is empty if the image has no code that the decoder can read. The decoder does not read QR codes.
  ///
  /// The result is a [QrFailure] with [QrFailureReason.invalidImage] if the data of the image is too short, and with
  /// [QrFailureReason.imageTooSmall] if the image is too small.
  static QrResult<List<RingResult>> decode(QrImage image, {bool stopAtFirst = false}) {
    if (failureOfImage<List<RingResult>>(image) case final failure?) return failure;
    final results = RingScanner().scan(image);
    return QrSuccess([...stopAtFirst ? results.take(1) : results]);
  }
}
