import 'package:pure_codes/src/aruco/aruco_format.dart';
import 'package:pure_codes/src/aruco/aruco_result.dart';
import 'package:pure_codes/src/aruco/aruco_scanner.dart';
import 'package:pure_codes/src/core/image.dart';
import 'package:pure_codes/src/core/image_check.dart';
import 'package:pure_codes/src/core/result.dart';
import 'package:pure_codes/src/shared_image.dart';

/// Reads ArUco markers and AprilTags from the pixels of an image.
abstract final class ArucoDecoder {
  /// Reads all the markers in [image], or only the first one if [stopAtFirst] is `true`.
  ///
  /// The decoder looks only for the [formats]. Without them, it looks for all the kinds. Give only the kinds that you
  /// use. A dark square in the image can look like a marker of another kind.
  ///
  /// The list is empty if the image has no marker that the decoder can read. The result is a [CodeFailure] with
  /// [CodeFailureReason.invalidImage] if the data of the image is too short, and with
  /// [CodeFailureReason.imageTooSmall] if the image is too small.
  static CodeResult<List<ArucoResult>> decode(
    CodeImage image, {
    Set<ArucoFormat> formats = const {...ArucoFormat.values},
    bool stopAtFirst = false,
  }) {
    if (failureOfImage<List<ArucoResult>>(image) case final failure?) return failure;
    final markers = ArucoScanner(formats).scan(SharedImage(image));
    return CodeSuccess([...stopAtFirst ? markers.take(1) : markers]);
  }
}
