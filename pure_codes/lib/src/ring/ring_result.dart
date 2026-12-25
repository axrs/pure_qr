import 'package:pure_codes/src/code_format.dart';
import 'package:pure_codes/src/ring/ring_symbol.dart';
import 'package:pure_codes/src/scanned_code.dart';

/// A position in an image, in pixels.
typedef RingCorner = ({double x, double y});

/// A Ring Code that the decoder read.
final class RingResult implements ScannedCode {
  /// Creates a result.
  const RingResult({
    required this.text,
    required this.corners,
    required this.size,
    required this.parityPercent,
    required this.repairedWords,
    required this.isMirrored,
    required this.isInverted,
  });

  /// The kind of code, which is always [MatrixFormat.ring].
  @override
  MatrixFormat get format => .ring;

  /// The text of the code.
  @override
  final String text;

  /// The corners of the code in the image: top left, top right, bottom right and bottom left of the upright code.
  @override
  final List<RingCorner> corners;

  /// The number of modules on a side, with the two rings.
  final int size;

  /// The part of the words that are for the error correction, as in [RingSymbol.parityPercent].
  final int parityPercent;

  /// The number of words that were wrong in the image.
  final int repairedWords;

  /// `true` if the image shows the code as a mirror does.
  final bool isMirrored;

  /// `true` if the code is light on a dark background.
  final bool isInverted;

  @override
  String toString() => 'RingResult(text: $text, size: $size, parityPercent: $parityPercent, corners: $corners)';
}
