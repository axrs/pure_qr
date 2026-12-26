import 'dart:math';

import 'cell_reader.dart';
import 'disc_pose.dart';
import 'gray_image.dart';
import 'groove_size.dart';
import 'hub_finder.dart';
import 'message.dart';
import 'turn_finder.dart';
import 'warp.dart';

/// The answer of the reader.
sealed class GrooveReading {
  const GrooveReading();
}

/// The reader found a disc and read it. The check sum shows that the message has no error.
final class GrooveRead extends GrooveReading {
  /// Creates the answer.
  const GrooveRead(this.message, this.size, this.error);

  /// The message of the disc.
  final GrooveMessage message;

  /// The size of the line.
  final GrooveSize size;

  /// The average error of the width of the line, in levels. A sharp photo has less than 0.3.
  final double error;
}

/// The reader found a disc, but it cannot read the line.
final class GrooveUnclear extends GrooveReading {
  /// Creates the answer.
  const GrooveUnclear(this.size, this.pixels);

  /// The size of the line, or `null` if the line is not clear at all.
  final GrooveSize? size;

  /// The width of the disc in the photo.
  final double pixels;
}

/// The photo has no disc.
final class GrooveMissing extends GrooveReading {
  /// Creates the answer.
  const GrooveMissing();
}

/// Reads the first disc of a [photo].
GrooveReading readGroove(GrayImage photo) {
  GrooveReading answer = const GrooveMissing();
  for (final hub in findHubs(photo)) {
    final reading = _readAt(photo, hub);
    if (reading is GrooveRead) return reading;
    if (answer is GrooveMissing) answer = reading;
  }
  return answer;
}

/// Other round things also look a little like the line. Their score is about 5, and the score of a disc is more than 10.
const double _leastScore = 7;

GrooveReading _readAt(GrayImage photo, Hub hub) {
  final radius = hub.radius / hubRadius;
  // More pixels than this do not help, but they cost time.
  final scale = min(1.0, 850 / radius);
  final side = 2.9 * radius;
  final image = photo.crop(hub.x, hub.y, side, scale);
  final center = image.width / 2;
  final pose = findPose(image, (x: center, y: center, radius: hub.radius * scale));
  if (pose == null) return const GrooveMissing();
  GrooveSize? size;
  final turns = findTurns(image, pose).where((turn) => turn.score > _leastScore).take(2).toList();
  if (turns.isEmpty) return const GrooveMissing();
  for (final turn in turns) {
    final warp = Warp(image, pose, turn.angle, turn.size)..fit();
    final cells = readCells(warp);
    if (cells == null) continue;
    size = turn.size;
    final bits = size.layout.ldpc.decode(cells.beliefs);
    final message = bits == null ? null : unpackMessage(bits, size.layout.infoBits);
    if (message != null) return GrooveRead(message, size, cells.error);
  }
  return GrooveUnclear(size, 2 * radius);
}
