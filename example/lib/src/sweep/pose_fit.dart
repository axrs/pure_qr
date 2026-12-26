import 'dart:math' as math;

import 'lens.dart';
import 'space.dart';

/// A corner of a code in the map, and its direction in a frame.
typedef CornerPair = ({Vec placed, Vec seen, double weight});

/// The expected error of the turn of the sensor from one read to the next, in radians.
const _turnError = 0.01;

/// The expected error of the direction of a corner, in pixels. The paper is not flat and the lens is not perfect, so it is
/// larger than the error of the decoder.
const _cornerError = 6.0;

/// The number of steps of a fit.
const _steps = 6;

/// Returns the center of the camera that puts the corners of [pairs] at their directions, if its turn is [turn].
///
/// The turn is known, so the equations are linear. The four corners of one code are sufficient, because the size of the
/// code gives the distance.
Vec? centerFor(Turn turn, List<CornerPair> pairs) {
  final system = LeastSquares(3);
  for (final (:placed, :seen, :weight) in pairs) {
    final point = turn.apply(placed);
    // The offset t = -turn(center) has to satisfy: (point + t).xy = seen.xy * (point + t).z
    system
      ..add([1, 0, -seen.x], seen.x * point.z - point.x, weight: weight)
      ..add([0, 1, -seen.y], seen.y * point.z - point.y, weight: weight);
  }
  final offset = system.solve();
  if (offset == null) return null;
  return turn.inverse.apply(Vec(offset[0], offset[1], offset[2])) * -1;
}

/// Returns [start] with a small turn and a small movement that put [pairs] at their directions.
///
/// The fit does not turn the camera more than the error of the sensor makes probable. A pair with a large error has a
/// small effect. Returns `null` if the fit fails.
Pose? fitPose(
  Pose start,
  List<CornerPair> pairs, {
  required Lens lens,
  double turnError = _turnError,
  int steps = _steps,
}) {
  final deviation = lens.pixel * _cornerError;
  var turned = Vec.zero;
  var pose = start;
  for (var step = 0; step < steps; step++) {
    final system = LeastSquares(6);
    final trust = 1 / (turnError * turnError);
    for (final (i, part) in [turned.x, turned.y, turned.z].indexed) {
      system
        ..add([for (var j = 0; j < 6; j++) i == j ? 1 : 0], -part, weight: trust)
        ..add([for (var j = 0; j < 6; j++) i + 3 == j ? 1 : 0], 0, weight: 1e-3);
    }
    for (final pair in pairs) {
      final point = seenFrom(pose, pair.placed);
      if (point.z < 1e-3) return null;
      final (x, y) = (point.x / point.z, point.y / point.z);
      final (errorX, errorY) = (pair.seen.x - x, pair.seen.y - y);
      final distance = math.sqrt(errorX * errorX + errorY * errorY) / deviation;
      final weight = pair.weight / (deviation * deviation) * (distance < 2 ? 1 : 2 / distance);
      final near = 1 / point.z;
      system
        ..add([-x * y, 1 + x * x, -y, near, 0, -x * near], errorX, weight: weight)
        ..add([-(1 + y * y), x * y, x, 0, near, -y * near], errorY, weight: weight);
    }
    final change = system.solve();
    if (change == null || change.any((value) => !value.isFinite)) return null;
    final turn = Vec(change[0], change[1], change[2]);
    turned += turn;
    final next = Turn.around(turn).after(pose.turn);
    // The movement is in the frame of the camera: point' = turn(point) + movement.
    pose = (turn: next, center: pose.center - next.inverse.apply(Vec(change[3], change[4], change[5])));
  }
  return pose;
}
