import 'package:pure_qr/src/drawing.dart';
import 'package:pure_qr/src/result.dart';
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
  });

  /// The look of the modules that are not in a finder pattern.
  final QrModuleStyle modules;

  /// The look of the finder patterns.
  final QrFinderStyle finders;

  /// The paint under the code and its quiet zone, or `null` for a transparent background.
  final QrFill? background;

  /// The width of the light area around the code, in modules. The QR standard asks for 4.
  final int quietZone;

  /// Returns a description of the first value that is not valid, or `null` if all the values are valid.
  String? get problem {
    final size = modules.size;
    if (!(size >= _minModuleSize && size <= 1)) return 'the module size is $size, but it must be $_minModuleSize to 1';
    if (quietZone < 0) return 'quietZone is $quietZone, but it must not be negative';
    return null;
  }

  /// Returns the drawing of [symbol] in this style.
  ///
  /// The result is a [QrFailure] with [QrFailureReason.invalidOptions] if a value of the style is not permitted.
  QrResult<QrDrawing> draw(QrSymbol symbol) {
    if (problem case final problem?) return QrFailure(.invalidOptions, problem);
    final offset = quietZone.toDouble();
    final finderRing = finders.ringFill ?? modules.fill;
    final layers = [
      QrLayer(fill: modules.fill, path: _modulesPath(symbol, offset)),
      QrLayer(fill: finderRing, path: _findersPath(symbol, offset, ring: true)),
      QrLayer(fill: finders.centerFill ?? finderRing, path: _findersPath(symbol, offset, ring: false)),
    ];
    return QrSuccess(
      QrDrawing(
        size: symbol.size + 2 * offset,
        background: background,
        layers: [...layers.where((l) => !l.path.isEmpty)],
      ),
    );
  }

  QrPath _modulesPath(QrSymbol symbol, double offset) {
    final builder = PathBuilder();
    final cells = _ModuleCells(symbol);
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
      if (ring) {
        _addFinderShape(builder, finders.ring, cx: cx, cy: cy, half: 3.5);
        _addFinderShape(builder, finders.ring, cx: cx, cy: cy, half: 2.5, hole: true);
      } else {
        _addFinderShape(builder, finders.center, cx: cx, cy: cy, half: 1.5);
      }
    }
    return builder.build();
  }
}

const _minModuleSize = 0.3;

/// The dark modules of a symbol that are not in a finder pattern.
final class _ModuleCells {
  _ModuleCells(this.symbol);

  final QrSymbol symbol;

  late final List<(int, int)> dark = [
    for (var y = 0; y < symbol.size; y++)
      for (var x = 0; x < symbol.size; x++)
        if (isDark(x, y)) (x, y),
  ];

  /// Returns `true` if the module at ([x], [y]) is dark and is not a part of a finder pattern.
  bool isDark(int x, int y) {
    final role = symbol.roleAt(x: x, y: y);
    return role != .finder && role != .separator && symbol.isDark(x: x, y: y);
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
};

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

/// Adds a finder shape of side `2 * half` around ([cx], [cy]). If [hole] is `true`, the shape goes counterclockwise.
void _addFinderShape(
  PathBuilder builder,
  QrFinderShape shape, {
  required double cx,
  required double cy,
  required double half,
  bool hole = false,
}) {
  final corners = switch (shape) {
    .square => (0.0, 0.0, 0.0, 0.0),
    .rounded => (0.4 * half, 0.4 * half, 0.4 * half, 0.4 * half),
    .circle => (half, half, half, half),
    .leaf => (0.7 * half, 0.0, 0.7 * half, 0.0),
  };
  builder.rect(x: cx - half, y: cy - half, width: 2 * half, height: 2 * half, corners: corners, hole: hole);
}
