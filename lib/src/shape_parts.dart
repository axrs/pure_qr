import 'package:pure_qr/src/drawing.dart';
import 'package:pure_qr/src/module_cells.dart';
import 'package:pure_qr/src/shape_pen.dart';

/// The areas of a shape that has more than one color: the main color, the second color, and the small details.
typedef ShapeParts = ({PathBuilder main, PathBuilder accent, PathBuilder detail});

/// Returns three empty parts.
ShapeParts newShapeParts() => (main: PathBuilder(), accent: PathBuilder(), detail: PathBuilder());

/// Adds all the dark modules of [cells] to [parts]. A shape with one color uses only the main part.
typedef ModulesDrawer = void Function(
  ShapeParts parts,
  ModuleCells cells, {
  required double offset,
  required double size,
});

/// Adds the ring or the center of one finder pattern around ([cx], [cy]) to [parts].
typedef FinderDrawer = void Function(ShapeParts parts, {required double cx, required double cy});

/// The drawings of the ring and of the center of a finder shape.
typedef FinderDrawers = ({FinderDrawer ring, FinderDrawer center});

/// A pen for each part of a shape. The three pens have the same middle and the same unit.
typedef PartPens = ({ShapePen main, ShapePen accent, ShapePen detail});

PartPens _pensAt(ShapeParts parts, {required double x, required double y, double scale = 1}) => (
  main: .new(parts.main, x: x, y: y, scale: scale),
  accent: .new(parts.accent, x: x, y: y, scale: scale),
  detail: .new(parts.detail, x: x, y: y, scale: scale),
);

/// Returns the drawings of a finder shape. Each function gets pens around the middle of the pattern, in modules.
FinderDrawers finderOf({
  required void Function(PartPens pens) ring,
  required void Function(PartPens pens) center,
}) => (
  ring: (parts, {required cx, required cy}) => ring(_pensAt(parts, x: cx, y: cy)),
  center: (parts, {required cx, required cy}) => center(_pensAt(parts, x: cx, y: cy)),
);

/// A rectangle of dark modules that one shape fills.
typedef ModuleTile = ({int x, int y, int columns, int rows});

/// Divides the dark modules into tiles of 2 x 2, 2 x 1, 1 x 2 modules and of 1 module, if [big], [wide] and [tall]
/// permit them.
List<ModuleTile> tilesOf(ModuleCells cells, {bool big = true, bool wide = true, bool tall = true}) {
  final used = <(int, int)>{};
  bool isFree(int x, int y) => cells.isDark(x, y) && !used.contains((x, y));
  final tiles = <ModuleTile>[];
  for (final (x, y) in cells.dark) {
    if (used.contains((x, y))) continue;
    final (right, down) = (isFree(x + 1, y), isFree(x, y + 1));
    final (columns, rows) = switch ((right, down)) {
      (true, true) when big && isFree(x + 1, y + 1) => (2, 2),
      (true, _) when wide => (2, 1),
      (_, true) when tall => (1, 2),
      _ => (1, 1),
    };
    used.addAll([
      for (var dy = 0; dy < rows; dy++)
        for (var dx = 0; dx < columns; dx++) (x + dx, y + dy),
    ]);
    tiles.add((x: x, y: y, columns: columns, rows: rows));
  }
  return tiles;
}

/// Returns a drawing that calls [draw] for each tile, with pens around the middle of the tile.
///
/// The unit of the pens is the size of a module. The center of each module of the tile must be dark, so a light
/// detail must not be at 0 in a tile of 1 module, or at -0.5 and 0.5 on the axis of a tile of 2 modules.
ModulesDrawer eachTile(
  void Function(PartPens pens, ModuleTile tile) draw, {
  bool big = false,
  bool wide = false,
  bool tall = false,
}) => (parts, cells, {required offset, required size}) {
  for (final tile in tilesOf(cells, big: big, wide: wide, tall: tall)) {
    final (x, y) = (tile.x + offset + tile.columns / 2, tile.y + offset + tile.rows / 2);
    draw(_pensAt(parts, x: x, y: y, scale: size), tile);
  }
};

/// Returns a drawing that calls [draw] for each module, with pens around its middle, and with the modules.
ModulesDrawer eachModule(void Function(PartPens pens, ModuleCells cells, {required int x, required int y}) draw) =>
    (parts, cells, {required offset, required size}) {
      for (final (x, y) in cells.dark) {
        draw(
          _pensAt(parts, x: x + offset + 0.5, y: y + offset + 0.5, scale: size),
          cells,
          x: x,
          y: y,
        );
      }
    };

/// Returns the pen of the main part or of the accent part. The part of a tile is always the same.
///
/// The accent part gets a number of tiles that is about [accent], from 0 to 1.
ShapePen bodyOf(PartPens pens, ModuleTile tile, {double accent = 0.5}) =>
    moduleNoise(tile.x, tile.y, 5) < accent ? pens.accent : pens.main;
