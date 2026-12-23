import 'dart:math' as math;

import 'package:pure_qr/src/christmas_shapes.dart';
import 'package:pure_qr/src/drawing.dart';
import 'package:pure_qr/src/easter_shapes.dart';
import 'package:pure_qr/src/halloween_shapes.dart';
import 'package:pure_qr/src/module_cells.dart';
import 'package:pure_qr/src/shape_parts.dart';
import 'package:pure_qr/src/shape_paths.dart';
import 'package:pure_qr/src/shapes.dart';
import 'package:pure_qr/src/themed_shapes.dart';

/// The position of a module, the offset of the code in the drawing, and the size of the shape.
typedef _Cell = ({int x, int y, double offset, double size});

typedef _ModuleDrawer = void Function(PathBuilder builder, ModuleCells cells, _Cell cell);

/// The drawing of the modules for each shape.
final moduleDrawers = <QrModuleShape, ModulesDrawer>{
  .square: _each((builder, _, cell) => _addSquare(builder, cell, radius: 0)),
  .rounded: _each((builder, _, cell) => _addSquare(builder, cell, radius: 0.3 * cell.size)),
  .dot: _each((builder, _, cell) => builder.circle(cx: _centerX(cell), cy: _centerY(cell), r: cell.size / 2)),
  .diamond: _each(_addDiamond),
  .connected: _each(_addConnected),
  .horizontalBars: _each(_drawHorizontalBar),
  .verticalBars: _each(_drawVerticalBar),
  .crayon: _each(_addCrayon),
  .circuit: _each(_addCircuit),
  .ripple: _each(_addRipple),
  .crossStitch: _each(_addCrossStitch),
  .octagon: _each(
    (builder, _, cell) => addShape(
      builder,
      octagonPoints(cx: _centerX(cell), cy: _centerY(cell), half: cell.size / 2, cut: 0.29 * cell.size),
    ),
  ),
  .pixel: _each((builder, _, cell) => addPixelGrid(builder, cx: _centerX(cell), cy: _centerY(cell), size: cell.size)),
  .heart: _each((builder, _, cell) => addHeart(builder, cx: _centerX(cell), cy: _centerY(cell), size: cell.size)),
  .plus: _each((builder, _, cell) => addPlus(builder, cx: _centerX(cell), cy: _centerY(cell), size: cell.size)),
  .confetti: _each(_addConfetti),
  .morse: addMorse,
  .gifts: addGifts,
  .snowflakes: addSnowflakes,
  .candyCanes: addCandyCanes,
  .lights: addLights,
  .gingerbread: addGingerbread,
  .easterEggs: addEasterEggs,
  .bunnies: addBunnies,
  .chicks: addChicks,
  .flowers: addFlowers,
  .carrots: addCarrots,
  .pumpkins: addPumpkins,
  .ghosts: addGhosts,
  .bats: addBats,
  .spiders: addSpiders,
  .candies: addCandies,
};

/// Returns a drawing that calls [draw] for each dark module.
ModulesDrawer _each(_ModuleDrawer draw) => (parts, cells, {required offset, required size}) {
  for (final (x, y) in cells.dark) {
    draw(parts.main, cells, (x: x, y: y, offset: offset, size: size));
  }
};

/// Adds a rectangle of 0.95 by 0.55 of the size, turned by an angle that comes from the position of the module.
void _addConfetti(PathBuilder builder, ModuleCells _, _Cell cell) {
  final angle = moduleNoise(cell.x, cell.y, 0) * math.pi;
  final points = turnedRectPoints(
    cx: _centerX(cell),
    cy: _centerY(cell),
    width: 0.95 * cell.size,
    height: 0.55 * cell.size,
    angle: angle,
  );
  addShape(builder, points);
}

double _centerX(_Cell cell) => cell.x + cell.offset + 0.5;

double _centerY(_Cell cell) => cell.y + cell.offset + 0.5;

void _addSquare(PathBuilder builder, _Cell cell, {required double radius}) {
  final half = cell.size / 2;
  builder.rect(
    x: _centerX(cell) - half,
    y: _centerY(cell) - half,
    width: cell.size,
    height: cell.size,
    corners: (radius, radius, radius, radius),
  );
}

void _addDiamond(PathBuilder builder, ModuleCells _, _Cell cell) {
  final (cx, cy, half) = (_centerX(cell), _centerY(cell), cell.size / 2);
  builder.polygon([(x: cx, y: cy - half), (x: cx + half, y: cy), (x: cx, y: cy + half), (x: cx - half, y: cy)]);
}

/// Adds a square that touches the dark modules next to it. A corner with no dark module on its two sides is round.
void _addConnected(PathBuilder builder, ModuleCells cells, _Cell cell) {
  final (x, y) = (cell.x, cell.y);
  final (up, right, down, left) = (
    cells.isDark(x, y - 1),
    cells.isDark(x + 1, y),
    cells.isDark(x, y + 1),
    cells.isDark(x - 1, y),
  );
  final r = cell.size / 2;
  double round(bool a, bool b) => a || b ? 0 : r;
  final (left0, top0) = (cell.x + cell.offset, cell.y + cell.offset);
  final inset = (1 - cell.size) / 2;
  builder.rect(
    x: left0 + (left ? 0 : inset),
    y: top0 + (up ? 0 : inset),
    width: 1 - (left ? 0 : inset) - (right ? 0 : inset),
    height: 1 - (up ? 0 : inset) - (down ? 0 : inset),
    corners: (round(up, left), round(up, right), round(down, right), round(down, left)),
  );
}

/// Adds a bar from the first module of a horizontal line of dark modules to the last.
void _drawHorizontalBar(PathBuilder builder, ModuleCells cells, _Cell cell) {
  if (cells.isDark(cell.x - 1, cell.y)) return;
  var end = cell.x;
  while (cells.isDark(end + 1, cell.y)) {
    end++;
  }
  _addBar(builder, cell, columns: end - cell.x + 1, rows: 1);
}

/// Adds a bar from the first module of a vertical line of dark modules to the last.
void _drawVerticalBar(PathBuilder builder, ModuleCells cells, _Cell cell) {
  if (cells.isDark(cell.x, cell.y - 1)) return;
  var end = cell.y;
  while (cells.isDark(cell.x, end + 1)) {
    end++;
  }
  _addBar(builder, cell, columns: 1, rows: end - cell.y + 1);
}

void _addBar(PathBuilder builder, _Cell cell, {required int columns, required int rows}) {
  final inset = (1 - cell.size) / 2;
  final r = cell.size / 2;
  builder.rect(
    x: cell.x + cell.offset + inset,
    y: cell.y + cell.offset + inset,
    width: columns - 2 * inset,
    height: rows - 2 * inset,
    corners: (r, r, r, r),
  );
}

typedef _Point = ({double x, double y});

/// Adds a straight stroke from [from] to [to], with the [width] and square ends.
///
/// The stroke goes clockwise, as the other shapes. Thus two shapes on the same pixels do not make a hole.
void _addStroke(PathBuilder builder, _Point from, _Point to, {required double width}) {
  final (dx, dy) = (to.x - from.x, to.y - from.y);
  final length = math.sqrt(dx * dx + dy * dy);
  if (length == 0) return;
  final (nx, ny) = (dy / length * width / 2, -dx / length * width / 2);
  builder.polygon([
    (x: from.x + nx, y: from.y + ny),
    (x: to.x + nx, y: to.y + ny),
    (x: to.x - nx, y: to.y - ny),
    (x: from.x - nx, y: from.y - ny),
  ]);
}

/// Adds 4 slanted strokes and a solid center. Each stroke has a width and ends that change a little from module to
/// module.
void _addCrayon(PathBuilder builder, ModuleCells _, _Cell cell) {
  final (cx, cy, s) = (_centerX(cell), _centerY(cell), cell.size);
  _addSquare(builder, (x: cell.x, y: cell.y, offset: cell.offset, size: 0.5 * s), radius: 0.1 * s);
  for (var k = 0; k < 4; k++) {
    double noise(int i) => moduleNoise(cell.x, cell.y, 4 * k + i) - 0.5;
    final middle = -0.36 + 0.24 * k + 0.06 * noise(0);
    final (left, right) = (-0.56 - 0.16 * noise(1), 0.56 + 0.16 * noise(2));
    _addStroke(
      builder,
      (x: cx + s * left, y: cy + s * (middle + 0.15)),
      (x: cx + s * right, y: cy + s * (middle - 0.15)),
      width: s * (0.26 + 0.1 * noise(3)),
    );
  }
}

/// Adds a trace to the dark module at the right and to the dark module below, and a pad if the module has only one
/// dark module next to it, or none.
void _addCircuit(PathBuilder builder, ModuleCells cells, _Cell cell) {
  final (x, y, s) = (cell.x, cell.y, cell.size);
  final (cx, cy, half) = (_centerX(cell), _centerY(cell), 0.25 * s);
  if (cells.isDark(x + 1, y)) _addStroke(builder, (x: cx - half, y: cy), (x: cx + 1 + half, y: cy), width: 0.5 * s);
  if (cells.isDark(x, y + 1)) _addStroke(builder, (x: cx, y: cy - half), (x: cx, y: cy + 1 + half), width: 0.5 * s);
  final neighbors = [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)].where((n) => cells.isDark(n.$1, n.$2)).length;
  if (neighbors <= 1) builder.circle(cx: cx, cy: cy, r: 0.42 * s);
}

/// Adds a dot with a radius from 70 to 100 percent of the half size, in waves from the center of the code.
void _addRipple(PathBuilder builder, ModuleCells cells, _Cell cell) {
  final middle = (cells.symbol.size - 1) / 2;
  final distance = math.sqrt(math.pow(cell.x - middle, 2) + math.pow(cell.y - middle, 2));
  final r = cell.size / 2 * (0.85 + 0.15 * math.cos(distance * 1.2));
  builder.circle(cx: _centerX(cell), cy: _centerY(cell), r: r);
}

/// Adds two diagonal threads that cross at the center of the module.
void _addCrossStitch(PathBuilder builder, ModuleCells _, _Cell cell) {
  final (cx, cy, h) = (_centerX(cell), _centerY(cell), 0.42 * cell.size);
  _addStroke(builder, (x: cx - h, y: cy - h), (x: cx + h, y: cy + h), width: 0.32 * cell.size);
  _addStroke(builder, (x: cx - h, y: cy + h), (x: cx + h, y: cy - h), width: 0.32 * cell.size);
}
