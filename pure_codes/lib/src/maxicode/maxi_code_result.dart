import 'package:pure_codes/src/code_format.dart';
import 'package:pure_codes/src/core/image_point.dart';
import 'package:pure_codes/src/maxicode/maxi_code_carrier.dart';
import 'package:pure_codes/src/scanned_code.dart';

/// A MaxiCode that a decoder read.
final class MaxiCodeResult implements ScannedCode {
  /// Creates a result.
  const MaxiCodeResult({
    required this.text,
    required this.corners,
    required this.mode,
    required this.carrier,
    required this.repairedWords,
  });

  /// The kind of code, which is always [MatrixFormat.maxiCode].
  @override
  MatrixFormat get format => .maxiCode;

  /// The text of the code, without the [carrier]. It can be empty if there is a carrier.
  @override
  final String text;

  /// The corners of the code in the image: top left, top right, bottom right and bottom left of the upright code.
  @override
  final List<ImagePoint> corners;

  /// The mode of the code: 2 or 3 with a [carrier], 4 for a text, and 5 for a text with more error correction.
  final int mode;

  /// The information for the transport of a parcel, or `null` if the code has none.
  final MaxiCodeCarrier? carrier;

  /// The number of words that the error correction repaired.
  final int repairedWords;

  @override
  String toString() => 'MaxiCodeResult($text, mode: $mode, carrier: $carrier)';
}
