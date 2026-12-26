import 'package:material_ui/material_ui.dart';

import 'captured.dart';
import 'code_type.dart';
import 'found_code.dart';
import 'geometry.dart';

/// The color of the box of a code that the app read for the first time a short time ago.
const newCodeColor = Color(0xFF6DD58C);

/// The color of the box of a code that the app read before.
const seenCodeColor = Color(0xFFFFB869);

/// The time for which a code is new.
const _newFor = Duration(seconds: 3);

/// The largest number of characters of the text on a label.
const _maxLabelLength = 28;

/// Draws a box around each code in the preview, and a label with its text. The box turns with the code.
class CodeOverlayPainter extends CustomPainter {
  /// Creates a painter for the [results] of the last frame.
  const CodeOverlayPainter({
    required this.results,
    required this.captured,
    required this.frameSize,
    required this.rotation,
    required this.now,
  });

  /// The codes of the last frame.
  final List<FoundCode> results;

  /// The codes that the app read, to know which codes are new.
  final CaptureStore captured;

  /// The size of the frame of the [results].
  final Size frameSize;

  /// The clockwise angle that makes the frame upright.
  final int rotation;

  /// The time of the paint.
  final DateTime now;

  @override
  void paint(Canvas canvas, Size size) {
    if (frameSize.isEmpty) return;
    final transform = FrameToPreview(frameSize: frameSize, rotation: rotation, previewSize: size);
    for (final result in results) {
      final corners = [for (final corner in result.corners) transform.map(corner)];
      final code = captured[result.key];
      final isNew = code == null || now.difference(code.firstSeen) < _newFor;
      final color = isNew ? newCodeColor : seenCodeColor;
      _paintBox(canvas, corners, color);
      // Most codes are QR codes, so the label names only the other kinds.
      final kind = result.type == CodeType.qr ? '' : '${result.type.label} · ';
      final text = '$kind${_short(result.text)}';
      _paintLabel(canvas, corners, color, isNew ? text : '$text · seen ×${code.reads}');
    }
  }

  void _paintBox(Canvas canvas, List<Offset> corners, Color color) {
    final path = Path()..addPolygon(corners, true);
    canvas
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..color = Colors.black38,
      )
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeJoin = StrokeJoin.round
          ..color = color,
      );
  }

  /// Draws [text] above the top side of the box, turned with the code.
  void _paintLabel(Canvas canvas, List<Offset> corners, Color color, String text) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(color: Color(0xFF0A1F12), fontSize: 12, fontWeight: FontWeight.w500),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final chip = Rect.fromLTWH(0, -painter.height - 10, painter.width + 12, painter.height + 6);
    canvas
      ..save()
      ..translate(corners[0].dx, corners[0].dy)
      ..rotate(FrameToPreview.angleOf(corners[0], corners[1]))
      ..drawRRect(RRect.fromRectAndRadius(chip, const Radius.circular(6)), Paint()..color = color);
    painter.paint(canvas, Offset(6, chip.top + 3));
    canvas.restore();
    painter.dispose();
  }

  @override
  bool shouldRepaint(CodeOverlayPainter oldDelegate) =>
      oldDelegate.results != results || oldDelegate.frameSize != frameSize || oldDelegate.rotation != rotation;
}

String _short(String text) {
  final line = text.replaceAll(RegExp(r'\s+'), ' ');
  return line.length <= _maxLabelLength ? line : '${line.substring(0, _maxLabelLength - 1)}…';
}
