import 'dart:math' as math;

import 'package:pure_qr/pure_qr.dart';
import 'package:pure_qr/src/code_frame.dart';
import 'package:pure_qr/src/frame_index.dart';
import 'package:test/test.dart';

/// Returns the frame of a code with 21 modules, turned by [angle], with modules of [moduleSize] pixels.
CodeFrame _frameAt(double x, double y, {required double angle, required double moduleSize}) {
  const distance = 14.0;
  final (cos, sin) = (math.cos(angle) * moduleSize * distance, math.sin(angle) * moduleSize * distance);
  Pattern at(double px, double py) => Pattern(x: px, y: py, moduleSize: moduleSize, count: 1);
  final topLeft = at(x, y);
  final topRight = at(x + cos, y + sin);
  final bottomLeft = at(x - sin, y + cos);
  return CodeFrame.of((
    bits: Bitmap(width: 21, height: 21),
    points: [topLeft, topRight, at(x + cos - sin, y + sin + cos), bottomLeft],
  ));
}

void main() {
  test('the index finds the same points in the frames as a check of each frame', () {
    final random = math.Random(4);
    final frames = [
      for (var i = 0; i < 40; i++)
        _frameAt(
          random.nextDouble() * 1000,
          random.nextDouble() * 1000,
          angle: random.nextDouble() * 2 * math.pi,
          moduleSize: 1 + random.nextDouble() * 8,
        ),
    ];
    final index = FrameIndex();
    frames.forEach(index.add);

    for (var i = 0; i < 20000; i++) {
      final point = (x: random.nextDouble() * 1200 - 100, y: random.nextDouble() * 1200 - 100);
      expect(index.contains(point), frames.any((frame) => frame.contains(point)), reason: '$point');
    }
  });

  test('an empty index has no points', () {
    expect(FrameIndex().contains((x: 5, y: 5)), isFalse);
  });
}
