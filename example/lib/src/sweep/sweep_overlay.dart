import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../overlay.dart';
import 'space.dart';
import 'sweep_map.dart';
import 'sweep_tracker.dart';

/// The color of a box that the app remembers, for a code that the decoder does not read now.
const rememberedCodeColor = Color(0xFF8AB4F8);

/// The time for which a code is new, and the time for which the app reads it "now".
const _newFor = Duration(seconds: 2);
const _readFor = Duration(milliseconds: 700);

/// The smallest z of a point that the camera can see.
const _minDepth = 0.05;

/// The color of the box of [code] at the time [now].
Color colorOf(PlacedCode code, DateTime now) {
  if (now.difference(code.foundAt) < _newFor) return newCodeColor;
  return now.difference(code.seenAt) < _readFor ? seenCodeColor : rememberedCodeColor;
}

/// Draws a box around each code of a sweep, also if the decoder does not read the code now. A dot at the side of the
/// preview shows the direction of each code that is not in the view.
class SweepPainter extends CustomPainter {
  /// Creates a painter that draws again when [tracker] gets a new frame.
  SweepPainter(this.tracker) : super(repaint: tracker);

  /// The tracker with the codes and the position of the camera.
  final SweepTracker tracker;

  @override
  void paint(Canvas canvas, Size size) {
    final (pose, lens) = (tracker.pose, tracker.lens);
    if (pose == null || lens == null) return;
    final scale = size.width / lens.uprightSize.width;
    final view = canvas.getLocalClipBounds().intersect(Offset.zero & size);
    final now = DateTime.now();
    for (final code in tracker.map.codes) {
      final color = colorOf(code, now).withValues(alpha: tracker.isLost ? 0.4 : 1);
      final corners = [for (final corner in code.corners) seenFrom(pose, corner)];
      final isAhead = corners.every((corner) => corner.z > _minDepth);
      final box = [
        if (isAhead)
          for (final corner in corners) lens.uprightOf(corner) * scale,
      ];
      if (isAhead && box.any(view.contains)) {
        _paintBox(canvas, box, color, '${code.number}');
      } else {
        _paintDot(canvas, view, seenFrom(pose, code.center), color);
      }
    }
  }

  void _paintBox(Canvas canvas, List<Offset> corners, Color color, String number) {
    final path = Path()..addPolygon(corners, true);
    Paint line(double width, Color color) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = width
      ..color = color;
    canvas
      ..drawPath(path, Paint()..color = color.withValues(alpha: color.a * 0.15))
      ..drawPath(path, line(7, Colors.black38))
      ..drawPath(path, line(4, color));
    final text = TextPainter(
      text: TextSpan(
        text: number,
        style: const TextStyle(color: Color(0xFF0A1F12), fontSize: 20, fontWeight: FontWeight.w600),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final radius = math.max(text.width, text.height) / 2 + 4;
    canvas.drawCircle(corners.first, radius, Paint()..color = color);
    text
      ..paint(canvas, corners.first - Offset(text.width / 2, text.height / 2))
      ..dispose();
  }

  void _paintDot(Canvas canvas, Rect view, Vec seen, Color color) {
    final direction = Offset(seen.x, seen.y);
    if (direction.distance < 1e-6) return;
    final area = view.deflate(16);
    final way = direction / direction.distance;
    final reach = math.min(
      way.dx == 0 ? double.infinity : area.width / 2 / way.dx.abs(),
      way.dy == 0 ? double.infinity : area.height / 2 / way.dy.abs(),
    );
    canvas
      ..drawCircle(area.center + way * reach, 10, Paint()..color = Colors.black38)
      ..drawCircle(area.center + way * reach, 7, Paint()..color = color);
  }

  @override
  bool shouldRepaint(SweepPainter oldDelegate) => oldDelegate.tracker != tracker;
}
