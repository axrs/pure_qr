import 'package:pure_codes/src/code_format.dart';
import 'package:pure_codes/src/core/image_point.dart';

/// A code of any kind that a decoder read: an `ArucoResult`, an `AztecResult`, a `BarcodeResult`, a
/// `DataMatrixResult`, a `MaxiCodeResult`, a `Pdf417Result` or a `RingResult`.
abstract interface class ScannedCode {
  /// The kind of code.
  CodeFormat get format;

  /// The text of the code. For an ArUco marker or an AprilTag, it is the number of the marker.
  String get text;

  /// The corners of the code in the image: top left, top right, bottom right and bottom left of the upright code.
  List<ImagePoint> get corners;
}
