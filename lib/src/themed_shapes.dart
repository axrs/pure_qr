import 'dart:math' as math;

import 'package:pure_qr/src/drawing.dart';
import 'package:pure_qr/src/module_cells.dart';
import 'package:pure_qr/src/shape_paths.dart';

/// The areas of a shape that has more than one color: the main color, the second color, and the small details.
typedef ShapeParts = ({PathBuilder main, PathBuilder accent, PathBuilder detail});

/// Returns three empty parts.
ShapeParts newShapeParts() => (main: PathBuilder(), accent: PathBuilder(), detail: PathBuilder());

/// Adds each horizontal line of dark modules as marks of Morse code.
///
/// A dah has 3 modules and is in the main part. A dit has 1 module and is in the accent part. A line of 5 modules thus
/// gives a dah and two dits.
void addMorse(ShapeParts parts, ModuleCells cells, {required double offset, required double size}) {
  for (final (x, y) in cells.dark) {
    if (cells.isDark(x - 1, y)) continue;
    var end = x;
    while (cells.isDark(end, y)) {
      end++;
    }
    for (var start = x; start < end;) {
      final length = end - start >= 3 ? 3 : 1;
      final builder = length == 3 ? parts.main : parts.accent;
      _addMark(builder, x: start + offset, y: y + offset, columns: length, size: size);
      start += length;
    }
  }
}

/// Adds a bar with round ends that fills [columns] modules from ([x], [y]) to the right.
void _addMark(PathBuilder builder, {required double x, required double y, required int columns, required double size}) {
  final (inset, r) = ((1 - size) / 2, size / 2);
  builder.rect(
    x: x + inset,
    y: y + inset,
    width: columns - 2 * inset,
    height: size,
    corners: (r, r, r, r),
  );
}

/// A rectangle of dark modules that one present fills.
typedef _Gift = ({int x, int y, int columns, int rows});

/// Adds the dark modules as presents. A module with no dark module next to it becomes a bauble or a star.
///
/// A ribbon is on the line between two modules, and never on the center of a module. Thus a light ribbon does not
/// change the color that a scanner reads.
void addGifts(ShapeParts parts, ModuleCells cells, {required double offset, required double size}) {
  for (final gift in _giftsOf(cells)) {
    final box = moduleNoise(gift.x, gift.y, 5) < 0.5 ? parts.main : parts.accent;
    final (x, y) = (gift.x + offset, gift.y + offset);
    if (gift.columns * gift.rows == 1) {
      _addOrnament(box, parts.detail, x: x + 0.5, y: y + 0.5, size: size, star: moduleNoise(gift.x, gift.y, 6) < 0.4);
      continue;
    }
    final inset = (1 - size) / 2;
    final (width, height) = (gift.columns - 2 * inset, gift.rows - 2 * inset);
    box.rect(x: x + inset, y: y + inset, width: width, height: height, corners: (0.14, 0.14, 0.14, 0.14));
    _addRibbon(parts.detail, gift, x: x, y: y, inset: inset);
  }
}

/// Divides the dark modules into presents of 2 x 2, 2 x 1 and 1 x 2 modules, and single modules.
List<_Gift> _giftsOf(ModuleCells cells) {
  final used = <(int, int)>{};
  bool isFree(int x, int y) => cells.isDark(x, y) && !used.contains((x, y));
  final gifts = <_Gift>[];
  for (final (x, y) in cells.dark) {
    if (used.contains((x, y))) continue;
    final (right, down) = (isFree(x + 1, y), isFree(x, y + 1));
    final (columns, rows) = switch ((right, down)) {
      (true, true) when isFree(x + 1, y + 1) => (2, 2),
      (true, _) => (2, 1),
      (false, true) => (1, 2),
      (false, false) => (1, 1),
    };
    used.addAll([
      for (var dy = 0; dy < rows; dy++)
        for (var dx = 0; dx < columns; dx++) (x + dx, y + dy),
    ]);
    gifts.add((x: x, y: y, columns: columns, rows: rows));
  }
  return gifts;
}

/// Adds the ribbon of a present between its modules, and a bow in its middle.
void _addRibbon(PathBuilder builder, _Gift gift, {required double x, required double y, required double inset}) {
  const width = 0.18;
  final (columns, rows) = (gift.columns, gift.rows);
  if (columns == 2) builder.rect(x: x + 1 - width / 2, y: y + inset, width: width, height: rows - 2 * inset);
  if (rows == 2) builder.rect(x: x + inset, y: y + 1 - width / 2, width: columns - 2 * inset, height: width);
  final (cx, cy) = (x + columns / 2, y + rows / 2);
  final loops = columns == rows
      ? const [(-0.18, -0.18), (0.18, -0.18), (0.18, 0.18), (-0.18, 0.18)]
      : [
          if (columns == 2) ...const [(-0.13, 0.0), (0.13, 0.0)] else ...const [(0.0, -0.13), (0.0, 0.13)],
        ];
  for (final (dx, dy) in loops) {
    builder.circle(cx: cx + dx, cy: cy + dy, r: columns == rows ? 0.17 : 0.13);
  }
}

/// Adds a star, or a bauble with a cap, around ([x], [y]).
void _addOrnament(
  PathBuilder builder,
  PathBuilder cap, {
  required double x,
  required double y,
  required double size,
  required bool star,
}) {
  if (star) return addShape(builder, starPoints(cx: x, cy: y + 0.03, outer: 0.58 * size, inner: 0.32 * size));
  cap.rect(x: x - 0.11 * size, y: y - 0.5 * size, width: 0.22 * size, height: 0.2 * size);
  builder.circle(cx: x, cy: y + 0.06 * size, r: 0.44 * size);
}

/// Adds the ring of a finder pattern around ([cx], [cy]) as Morse code: a dah in the middle of each side, in the main
/// part, and dits at the corners, in the accent part.
///
/// The dahs are as thick as a module. A line through the center of the pattern thus crosses the correct widths.
void addTelegraphRing(ShapeParts parts, {required double cx, required double cy}) {
  const length = 2.92;
  const round = (0.5, 0.5, 0.5, 0.5);
  void dit(double dx, double dy) => parts.accent.circle(cx: cx + dx, cy: cy + dy, r: 0.46);
  for (final side in const [-3.0, 3.0]) {
    parts.main
      ..rect(x: cx - length / 2, y: cy + side - 0.5, width: length, height: 1, corners: round)
      ..rect(x: cx + side - 0.5, y: cy - length / 2, width: 1, height: length, corners: round);
    for (final along in const [-3.0, -2.0, 2.0, 3.0]) {
      dit(along, side);
      if (along.abs() == 2) dit(side, along);
    }
  }
}

/// Adds the center of a finder pattern as the knob of a telegraph key from above: a disc on a disc.
void addTelegraphKnob(ShapeParts parts, {required double cx, required double cy}) {
  parts.main.circle(cx: cx, cy: cy, r: 1.5);
  parts.accent.circle(cx: cx, cy: cy, r: 0.95);
}

/// Adds the ring of a finder pattern as a wreath of leaves, with berries and a bow in the accent part.
void addWreath(ShapeParts parts, {required double cx, required double cy}) {
  addShape(parts.main, starPoints(cx: cx, cy: cy, outer: 3.72, inner: 3.36, points: 22));
  parts.main.circle(cx: cx, cy: cy, r: 2.5, hole: true);
  for (final degrees in const [-90, -30, 30, 150, 210]) {
    final angle = degrees * math.pi / 180;
    parts.accent.circle(cx: cx + 3 * math.cos(angle), cy: cy + 3 * math.sin(angle), r: 0.3);
  }
  _addBow(parts.accent, cx: cx, cy: cy + 3, half: 1.15);
}

/// Adds the center of a finder pattern as a present, with a ribbon and a bow in the accent part.
///
/// The ribbon is on the line that a scanner uses to find the pattern. Thus give the ribbon a dark color too.
void addGiftCenter(ShapeParts parts, {required double cx, required double cy}) {
  parts.main.rect(x: cx - 1.5, y: cy - 1.5, width: 3, height: 3, corners: (0.25, 0.25, 0.25, 0.25));
  parts.accent
    ..rect(x: cx - 0.25, y: cy - 1.5, width: 0.5, height: 3)
    ..rect(x: cx - 1.5, y: cy - 0.25, width: 3, height: 0.5);
  _addBow(parts.accent, cx: cx, cy: cy, half: 0.95);
}

/// Adds a bow of two loops and a knot, from `cx - half` to `cx + half`.
void _addBow(PathBuilder builder, {required double cx, required double cy, required double half}) {
  final height = 0.46 * half;
  addShape(builder, [(x: cx - half, y: cy - height), (x: cx, y: cy), (x: cx - half, y: cy + height)]);
  addShape(builder, [(x: cx + half, y: cy - height), (x: cx + half, y: cy + height), (x: cx, y: cy)]);
  builder.circle(cx: cx, cy: cy, r: 0.26 * half);
}
