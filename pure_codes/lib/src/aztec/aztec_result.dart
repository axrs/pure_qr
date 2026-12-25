import 'package:pure_codes/src/code_format.dart';
import 'package:pure_codes/src/core/image_point.dart';
import 'package:pure_codes/src/scanned_code.dart';

/// An Aztec code that a decoder read.
final class AztecResult implements ScannedCode {
  /// Creates a result.
  const AztecResult({
    required this.text,
    required this.corners,
    required this.size,
    required this.layers,
    required this.isCompact,
    required this.repairedWords,
    required this.isMirrored,
    required this.isInverted,
  });

  /// The kind of code, which is always [MatrixFormat.aztec].
  @override
  MatrixFormat get format => .aztec;

  /// The text of the code.
  @override
  final String text;

  /// The corners of the code in the image: top left, top right, bottom right and bottom left of the upright code.
  @override
  final List<ImagePoint> corners;

  /// The number of modules on a side.
  final int size;

  /// The number of layers of data around the center.
  final int layers;

  /// `true` for a small code, with a smaller center.
  final bool isCompact;

  /// The number of words that the error correction repaired.
  final int repairedWords;

  /// `true` if the image shows the code as in a mirror.
  final bool isMirrored;

  /// `true` if the code is light on a dark background.
  final bool isInverted;

  @override
  String toString() => 'AztecResult($text, size: $size)';
}
