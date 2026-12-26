import 'dart:math';
import 'dart:typed_data';

import 'groove_size.dart';
import 'message.dart';

/// A disc that is ready to draw.
final class GrooveDisc {
  GrooveDisc._(this.size, this.levels);

  /// The size of the line.
  final GrooveSize size;

  /// The level of each cell, from 0 to the number of levels - 1.
  final Uint8List levels;

  /// Makes a disc with [message]. Returns `null` if the message is too long for [size].
  static GrooveDisc? encode(GrooveMessage message, GrooveSize size) {
    final layout = size.layout;
    final data = packMessage(message, layout);
    if (data == null) return null;
    final coded = layout.ldpc.encode(data);
    final levels = Uint8List.fromList(layout.pilotLevels);
    for (var i = 0; i < layout.data.length; i++) {
      var code = 0;
      for (var bit = 0; bit < size.bits; bit++) {
        code = code << 1 | coded[i * size.bits + bit];
      }
      // Two levels that are next to each other differ in one bit only.
      levels[layout.data[i]] = code ^ (code >> 1);
    }
    return GrooveDisc._(size, levels);
  }

  /// The width of the line at a cell of a turn, as a part of the pitch.
  double _widthAt(int turn, int cell) {
    final layout = size.layout;
    final at = layout.starts[turn] + cell;
    final level = at < 0 || at >= layout.cellCount ? 0.5 : levels[at] / (size.levels - 1);
    return 0.16 + 0.68 * level;
  }

  /// Whether the line, the rim or the dot covers a point. The disc has the radius 1.
  bool isInk(double x, double y) {
    final radius = sqrt(x * x + y * y);
    if (radius < hubRadius || radius > rimInner && radius <= 1) return true;
    if (radius > dataOuter || radius < dataInner) return false;
    var part = atan2(y, x) / (2 * pi);
    if (part < 0) part += 1;
    final depth = (dataOuter - radius) / size.pitch - part;
    final turn = depth.floor();
    if (turn < 0 || turn >= size.layout.turns) return false;
    final position = part * size.layout.counts[turn] - 0.5;
    final cell = position.floor();
    final share = position - cell;
    final width = _widthAt(turn, cell) * (1 - share) + _widthAt(turn, cell + 1) * share;
    return (depth - turn - 0.5).abs() < width / 2;
  }

  /// The line as closed shapes, one for each turn. Each shape is a list of x and y.
  Iterable<Float64List> get turnShapes sync* {
    for (var turn = 0; turn < size.layout.turns; turn++) {
      yield _turnShape(turn);
    }
  }

  Float64List _turnShape(int turn) {
    final count = size.layout.counts[turn];
    final points = Float64List(4 * (count + 2));
    for (var i = 0; i <= count + 1; i++) {
      // The first and the last point are on the start of the turn. The others are on the centers of the cells.
      final part = ((i - 0.5) / count).clamp(0.0, 1.0);
      final width = switch (i) {
        0 => (_widthAt(turn, -1) + _widthAt(turn, 0)) / 2,
        _ when i == count + 1 => (_widthAt(turn, count - 1) + _widthAt(turn, count)) / 2,
        _ => _widthAt(turn, i - 1),
      };
      final radius = dataOuter - (turn + 0.5 + part) * size.pitch;
      _put(points, 2 * i, radius + width * size.pitch / 2, part);
      _put(points, points.length - 2 - 2 * i, radius - width * size.pitch / 2, part);
    }
    return points;
  }

  void _put(Float64List points, int at, double radius, double part) {
    points[at] = radius * cos(2 * pi * part);
    points[at + 1] = radius * sin(2 * pi * part);
  }
}
