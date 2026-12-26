import 'dart:ui';

import 'package:pure_qr/pure_qr.dart';

import 'code_type.dart';

/// A code of any kind in a frame.
class FoundCode {
  /// Creates a code.
  const FoundCode({required this.type, required this.text, required this.corners, this.qr});

  /// Creates a code from the [result] of `QrDecoder` or a `QrWorker`.
  FoundCode.ofQr(QrDecodeResult result)
    : this(
        type: CodeType.qr,
        text: result.text,
        corners: [for (final corner in result.corners) Offset(corner.x, corner.y)],
        qr: result,
      );

  /// The kind of code.
  final CodeType type;

  /// The text, or the number of a marker.
  final String text;

  /// The corners in the frame: top left, top right, bottom right, bottom left.
  final List<Offset> corners;

  /// All the fields of the result for a QR code, or `null` for a different kind.
  final QrDecodeResult? qr;

  /// A value that is the same for each read of this code. Two kinds can have the same text.
  String get key => keyOf(type, text);

  /// Returns the [key] of a code of the kind [type] with [text].
  static String keyOf(CodeType type, String text) => '${type.name}:$text';
}
