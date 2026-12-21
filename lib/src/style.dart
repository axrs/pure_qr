import 'dart:math' as math;

import 'package:pure_qr/src/drawing.dart';
import 'package:pure_qr/src/logo.dart';
import 'package:pure_qr/src/picture.dart';
import 'package:pure_qr/src/result.dart';
import 'package:pure_qr/src/shape_paths.dart';
import 'package:pure_qr/src/symbol.dart';

/// The shape of a dark module.
enum QrModuleShape {
  /// A square.
  square,

  /// A circle.
  dot,

  /// A square with round corners.
  rounded,

  /// A square that stands on a corner.
  diamond,

  /// A square that joins the dark modules next to it, with round outer corners.
  connected,

  /// A bar for each horizontal line of dark modules, with round ends.
  horizontalBars,

  /// A bar for each vertical line of dark modules, with round ends.
  verticalBars,

  /// Slanted strokes of a crayon that go a little out of the module, as a picture that a child colors.
  crayon,

  /// The traces of a circuit board between the dark modules next to each other, with a pad at each end.
  circuit,

  /// Dots that become larger and smaller in waves from the center of the code.
  ripple,

  /// An X of two threads, as in cross-stitch.
  crossStitch,

  /// A square with cut corners.
  octagon,

  /// 3 x 3 small squares, as the pixels of a screen.
  pixel,

  /// A heart.
  heart,

  /// A plus sign, as a mark on the drawing of an engineer.
  plus,

  /// A rectangle that turns by a different angle in each module, as paper confetti.
  confetti,
}

/// The shape of the ring or of the center of a finder pattern.
enum QrFinderShape {
  /// A square.
  square,

  /// A square with round corners.
  rounded,

  /// A circle.
  circle,

  /// A square with round top left and bottom right corners.
  leaf,

  /// A square with edges that are not straight, as if drawn by hand.
  sketch,

  /// A square with cut corners.
  octagon,

  /// A small square for each module, with a narrow gap between them.
  pixel,

  /// A flower with 8 round petals.
  flower,

  /// A square with a square notch in each corner.
  notched,

  /// A bead for each module, as a string of beads.
  beads,
}

/// The look of the dark modules that are not in a finder pattern.
final class QrModuleStyle {
  /// Creates the look of the modules.
  const QrModuleStyle({this.shape = .square, this.size = 1, this.fill = const QrFill.solid(0xFF000000)});

  /// The shape of each module.
  final QrModuleShape shape;

  /// The size of the shape, as a part of the module, from 0.3 to 1.
  ///
  /// A scanner reads the center of each module. A small size makes the code lighter, but harder to read from far away.
  final double size;

  /// The paint of the modules.
  final QrFill fill;
}

/// The look of the three finder patterns.
final class QrFinderStyle {
  /// Creates the look of the finder patterns.
  const QrFinderStyle({this.ring = .square, this.center = .square, this.ringFill, this.centerFill});

  /// The shape of the dark ring of 7 modules.
  final QrFinderShape ring;

  /// The shape of the dark center of 3 modules.
  final QrFinderShape center;

  /// The paint of the ring, or `null` for the paint of the modules.
  final QrFill? ringFill;

  /// The paint of the center, or `null` for the paint of the ring.
  final QrFill? centerFill;
}

/// The look of a styled code.
///
/// Use [draw] to get a [QrDrawing], and `QrSvg` to get SVG text. The finder patterns keep their proportions and every
/// module keeps a dark or light center, so that scanners can read the code.
final class QrStyle {
  /// Creates a style. The default is black squares on white, with a quiet zone of 4 modules.
  const QrStyle({
    this.modules = const QrModuleStyle(),
    this.finders = const QrFinderStyle(),
    this.background = const QrFill.solid(0xFFFFFFFF),
    this.quietZone = 4,
    this.logo,
    this.picture,
  });

  /// The look of the modules that are not in a finder pattern.
  final QrModuleStyle modules;

  /// The look of the finder patterns.
  final QrFinderStyle finders;

  /// The paint under the code and its quiet zone, or `null` for a transparent background.
  final QrFill? background;

  /// The width of the light area around the code, in modules. The QR standard asks for 4.
  final int quietZone;

  /// The logo in the middle of the code, or `null` for no logo.
  final QrLogo? logo;

  /// The picture that shows through the modules, or `null` for no picture. A picture replaces the fill of the modules.
  final QrPicture? picture;

  /// Returns a description of the first value that is not valid, or `null` if all the values are valid.
  String? get problem {
    final size = modules.size;
    if (!(size >= _minModuleSize && size <= 1)) return 'the module size is $size, but it must be $_minModuleSize to 1';
    if (quietZone < 0) return 'quietZone is $quietZone, but it must not be negative';
    return logo?.problem ?? picture?.problem;
  }

  /// Returns the drawing of [symbol] in this style.
  ///
  /// The result is a [QrFailure] with [QrFailureReason.invalidOptions] if a value of the style is not permitted, or
  /// with [QrFailureReason.logoTooLarge] if the error correction of [symbol] cannot repair the modules under the logo.
  QrResult<QrDrawing> draw(QrSymbol symbol) {
    if (problem case final problem?) return QrFailure(.invalidOptions, problem);
    if (logo?.whyNotIn(symbol) case final reason?) return QrFailure(.logoTooLarge, reason);
    final offset = quietZone.toDouble();
    final finderRing = finders.ringFill ?? modules.fill;
    final layers = [
      if (_pictureFill(symbol, offset, dark: false) case final light?)
        QrLayer(fill: light, path: _lightModulesPath(symbol, offset)),
      QrLayer(fill: _pictureFill(symbol, offset, dark: true) ?? modules.fill, path: _modulesPath(symbol, offset)),
      QrLayer(fill: finderRing, path: _findersPath(symbol, offset, ring: true)),
      QrLayer(fill: finders.centerFill ?? finderRing, path: _findersPath(symbol, offset, ring: false)),
    ];
    return QrSuccess(
      QrDrawing(
        size: symbol.size + 2 * offset,
        background: background,
        layers: [...layers.where((l) => !l.path.isEmpty)],
        logo: _logoLayer(symbol, offset),
      ),
    );
  }

  /// Returns a fill with the dark or the light color of the picture for each module, or `null` if the style has no
  /// picture.
  QrFill? _pictureFill(QrSymbol symbol, double offset, {required bool dark}) {
    final picture = this.picture;
    if (picture == null) return null;
    final side = symbol.size + 2 * offset;
    return QrFill.cells(
      origin: (x: offset / side, y: offset / side),
      cell: 1 / side,
      columns: symbol.size,
      colors: picture.colorsFor(symbol, dark: dark),
    );
  }

  /// Returns a square for each module that is not in a finder pattern and is not under the logo.
  QrPath _lightModulesPath(QrSymbol symbol, double offset) {
    final builder = PathBuilder();
    final cells = _ModuleCells(symbol, logo: logo);
    for (var y = 0; y < symbol.size; y++) {
      for (var x = 0; x < symbol.size; x++) {
        if (cells.isFree(x, y)) builder.rect(x: x + offset, y: y + offset, width: 1, height: 1);
      }
    }
    return builder.build();
  }

  QrLogoLayer? _logoLayer(QrSymbol symbol, double offset) {
    final logo = this.logo;
    if (logo == null) return null;
    final side = logo.size * symbol.size;
    final start = offset + (symbol.size - side) / 2;
    return QrLogoLayer(logo: logo, x: start, y: start, side: side);
  }

  QrPath _modulesPath(QrSymbol symbol, double offset) {
    final builder = PathBuilder();
    final cells = _ModuleCells(symbol, logo: logo);
    final draw = _moduleDrawers[modules.shape] ?? _addDiamond;
    for (final (x, y) in cells.dark) {
      draw(builder, cells, (x: x, y: y, offset: offset, size: modules.size));
    }
    return builder.build();
  }

  QrPath _findersPath(QrSymbol symbol, double offset, {required bool ring}) {
    final builder = PathBuilder();
    final last = symbol.size - 7.0;
    for (final (x, y) in [(0.0, 0.0), (last, 0.0), (0.0, last)]) {
      final (cx, cy) = (x + offset + 3.5, y + offset + 3.5);
      _addFinderPart(builder, ring ? finders.ring : finders.center, cx: cx, cy: cy, ring: ring);
    }
    return builder.build();
  }
}

const _minModuleSize = 0.3;

/// The dark modules of a symbol that are not in a finder pattern.
final class _ModuleCells {
  _ModuleCells(this.symbol, {this.logo});

  final QrSymbol symbol;

  /// The logo. The modules under it are not drawn.
  final QrLogo? logo;

  late final List<(int, int)> dark = [
    for (var y = 0; y < symbol.size; y++)
      for (var x = 0; x < symbol.size; x++)
        if (isDark(x, y)) (x, y),
  ];

  /// Returns `true` if the module at ([x], [y]) is dark, is not a part of a finder pattern, and is not under the logo.
  bool isDark(int x, int y) => symbol.isDark(x: x, y: y) && isFree(x, y);

  /// Returns `true` if the module at ([x], [y]) is in the code, is not a part of a finder pattern, and is not under
  /// the logo.
  bool isFree(int x, int y) {
    final role = symbol.roleAt(x: x, y: y);
    if (role == .finder || role == .separator || role == .quietZone) return false;
    return !(logo?.covers(symbol, x: x, y: y) ?? false);
  }
}

/// The position of a module, the offset of the code in the drawing, and the size of the shape.
typedef _Cell = ({int x, int y, double offset, double size});

typedef _ModuleDrawer = void Function(PathBuilder builder, _ModuleCells cells, _Cell cell);

final _moduleDrawers = <QrModuleShape, _ModuleDrawer>{
  .square: (builder, _, cell) => _addSquare(builder, cell, radius: 0),
  .rounded: (builder, _, cell) => _addSquare(builder, cell, radius: 0.3 * cell.size),
  .dot: (builder, _, cell) => builder.circle(cx: _centerX(cell), cy: _centerY(cell), r: cell.size / 2),
  .diamond: _addDiamond,
  .connected: _addConnected,
  .horizontalBars: _drawHorizontalBar,
  .verticalBars: _drawVerticalBar,
  .crayon: _addCrayon,
  .circuit: _addCircuit,
  .ripple: _addRipple,
  .crossStitch: _addCrossStitch,
  .octagon: (builder, _, cell) => addShape(
    builder,
    octagonPoints(cx: _centerX(cell), cy: _centerY(cell), half: cell.size / 2, cut: 0.29 * cell.size),
  ),
  .pixel: (builder, _, cell) => addPixelGrid(builder, cx: _centerX(cell), cy: _centerY(cell), size: cell.size),
  .heart: (builder, _, cell) => addHeart(builder, cx: _centerX(cell), cy: _centerY(cell), size: cell.size),
  .plus: (builder, _, cell) => addPlus(builder, cx: _centerX(cell), cy: _centerY(cell), size: cell.size),
  .confetti: _addConfetti,
};

/// Adds a rectangle of 0.95 by 0.55 of the size, turned by an angle that comes from the position of the module.
void _addConfetti(PathBuilder builder, _ModuleCells _, _Cell cell) {
  final angle = _noise(cell.x, cell.y, 0) * math.pi;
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

void _addDiamond(PathBuilder builder, _ModuleCells _, _Cell cell) {
  final (cx, cy, half) = (_centerX(cell), _centerY(cell), cell.size / 2);
  builder.polygon([(x: cx, y: cy - half), (x: cx + half, y: cy), (x: cx, y: cy + half), (x: cx - half, y: cy)]);
}

/// Adds a square that touches the dark modules next to it. A corner with no dark module on its two sides is round.
void _addConnected(PathBuilder builder, _ModuleCells cells, _Cell cell) {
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
void _drawHorizontalBar(PathBuilder builder, _ModuleCells cells, _Cell cell) {
  if (cells.isDark(cell.x - 1, cell.y)) return;
  var end = cell.x;
  while (cells.isDark(end + 1, cell.y)) {
    end++;
  }
  _addBar(builder, cell, columns: end - cell.x + 1, rows: 1);
}

/// Adds a bar from the first module of a vertical line of dark modules to the last.
void _drawVerticalBar(PathBuilder builder, _ModuleCells cells, _Cell cell) {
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

/// Returns a number from 0 to 1 that is always the same for the same [x], [y] and [i].
///
/// The number has no relation to the numbers of the modules next to it. It is safe for web, because no value is
/// larger than 2 to the power of 53.
double _noise(int x, int y, int i) {
  var h = ((x + 7) * 73856093) ^ ((y + 13) * 19349663) ^ ((i + 3) * 83492791);
  h = ((h & 0xFFFFFF) * 2654435) & 0xFFFFFF;
  h ^= h >> 11;
  return (h & 0xFFFFFF) / 0xFFFFFF;
}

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
void _addCrayon(PathBuilder builder, _ModuleCells _, _Cell cell) {
  final (cx, cy, s) = (_centerX(cell), _centerY(cell), cell.size);
  _addSquare(builder, (x: cell.x, y: cell.y, offset: cell.offset, size: 0.5 * s), radius: 0.1 * s);
  for (var k = 0; k < 4; k++) {
    double noise(int i) => _noise(cell.x, cell.y, 4 * k + i) - 0.5;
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
void _addCircuit(PathBuilder builder, _ModuleCells cells, _Cell cell) {
  final (x, y, s) = (cell.x, cell.y, cell.size);
  final (cx, cy, half) = (_centerX(cell), _centerY(cell), 0.25 * s);
  if (cells.isDark(x + 1, y)) _addStroke(builder, (x: cx - half, y: cy), (x: cx + 1 + half, y: cy), width: 0.5 * s);
  if (cells.isDark(x, y + 1)) _addStroke(builder, (x: cx, y: cy - half), (x: cx, y: cy + 1 + half), width: 0.5 * s);
  final neighbors = [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)].where((n) => cells.isDark(n.$1, n.$2)).length;
  if (neighbors <= 1) builder.circle(cx: cx, cy: cy, r: 0.42 * s);
}

/// Adds a dot with a radius from 70 to 100 percent of the half size, in waves from the center of the code.
void _addRipple(PathBuilder builder, _ModuleCells cells, _Cell cell) {
  final middle = (cells.symbol.size - 1) / 2;
  final distance = math.sqrt(math.pow(cell.x - middle, 2) + math.pow(cell.y - middle, 2));
  final r = cell.size / 2 * (0.85 + 0.15 * math.cos(distance * 1.2));
  builder.circle(cx: _centerX(cell), cy: _centerY(cell), r: r);
}

/// Adds two diagonal threads that cross at the center of the module.
void _addCrossStitch(PathBuilder builder, _ModuleCells _, _Cell cell) {
  final (cx, cy, h) = (_centerX(cell), _centerY(cell), 0.42 * cell.size);
  _addStroke(builder, (x: cx - h, y: cy - h), (x: cx + h, y: cy + h), width: 0.32 * cell.size);
  _addStroke(builder, (x: cx - h, y: cy + h), (x: cx + h, y: cy - h), width: 0.32 * cell.size);
}

/// Adds a square of side `2 * half` around ([cx], [cy]) with edges that move up to 0.06 modules in or out.
void _addSketch(
  PathBuilder builder, {
  required double cx,
  required double cy,
  required double half,
  bool hole = false,
}) {
  final steps = (2 * half / 0.5).round();
  final points = <_Point>[];
  for (final (side, (dx, dy)) in [(1.0, 0.0), (0.0, 1.0), (-1.0, 0.0), (0.0, -1.0)].indexed) {
    final (startX, startY) = (cx - half * (dx - dy), cy - half * (dy + dx));
    for (var i = 0; i < steps; i++) {
      final wobble = 0.12 * (_noise((cx * 4).round() + i, (cy * 4).round() + side, (half * 4).round()) - 0.5);
      final along = 2 * half * i / steps;
      points.add((x: startX + dx * along - dy * wobble, y: startY + dy * along + dx * wobble));
    }
  }
  builder.polygon(hole ? points.reversed.toList() : points);
}

/// Adds the ring of 7 modules, or the center of 3 modules, of a finder pattern around ([cx], [cy]).
void _addFinderPart(
  PathBuilder builder,
  QrFinderShape shape, {
  required double cx,
  required double cy,
  required bool ring,
}) {
  // The center of a pixel finder is one block. A gap between blocks of the center crosses each scan line of a decoder.
  if (shape == .pixel && !ring) {
    return builder.rect(x: cx - 1.44, y: cy - 1.44, width: 2.88, height: 2.88, corners: (0.08, 0.08, 0.08, 0.08));
  }
  if (shape == .pixel || shape == .beads) return _addFinderPieces(builder, shape, cx: cx, cy: cy, ring: ring);
  if (!ring) return _addFinderShape(builder, shape, cx: cx, cy: cy, half: 1.5);
  _addFinderShape(builder, shape, cx: cx, cy: cy, half: 3.5);
  // A notched ring has a square hole. Notches in the hole make the corners of the ring too thin.
  _addFinderShape(builder, shape == .notched ? .square : shape, cx: cx, cy: cy, half: 2.5, hole: true);
}

/// Adds a small shape for each module of the ring, or of the center, of a finder pattern around ([cx], [cy]).
///
/// A bead goes a little out of its module, so that a line through the center of the pattern crosses no gap. A pixel
/// block of the ring has gaps only between the modules along the ring. A line through the center crosses no gap.
void _addFinderPieces(
  PathBuilder builder,
  QrFinderShape shape, {
  required double cx,
  required double cy,
  required bool ring,
}) {
  final last = ring ? 3 : 1;
  for (var row = -last; row <= last; row++) {
    for (var column = -last; column <= last; column++) {
      if (ring && row.abs() != last && column.abs() != last) continue;
      final (x, y) = (cx + column, cy + row);
      if (shape == .beads) {
        builder.circle(cx: x, cy: y, r: ring ? 0.56 : 0.6);
      } else {
        builder.rect(x: x - 0.44, y: y - 0.44, width: 0.88, height: 0.88, corners: (0.08, 0.08, 0.08, 0.08));
      }
    }
  }
}

/// Adds a finder shape of side `2 * half` around ([cx], [cy]). If [hole] is `true`, the shape goes counterclockwise.
void _addFinderShape(
  PathBuilder builder,
  QrFinderShape shape, {
  required double cx,
  required double cy,
  required double half,
  bool hole = false,
}) {
  final points = switch (shape) {
    .octagon => octagonPoints(cx: cx, cy: cy, half: half, cut: 0.3 * half),
    .notched => notchedPoints(cx: cx, cy: cy, half: half, notch: 0.17 * half),
    .flower => flowerPoints(cx: cx, cy: cy, radius: half),
    .square || .rounded || .circle || .leaf || .sketch || .pixel || .beads => null,
  };
  if (points != null) return addShape(builder, points, hole: hole);
  if (shape == .sketch) return _addSketch(builder, cx: cx, cy: cy, half: half, hole: hole);
  final corners = switch (shape) {
    .rounded => (0.4 * half, 0.4 * half, 0.4 * half, 0.4 * half),
    .circle => (half, half, half, half),
    .leaf => (0.7 * half, 0.0, 0.7 * half, 0.0),
    .square || .sketch || .octagon || .pixel || .flower || .notched || .beads => (0.0, 0.0, 0.0, 0.0),
  };
  builder.rect(x: cx - half, y: cy - half, width: 2 * half, height: 2 * half, corners: corners, hole: hole);
}
