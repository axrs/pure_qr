import 'package:pure_qr/src/module_cells.dart';
import 'package:pure_qr/src/shape_parts.dart';
import 'package:pure_qr/src/shape_pen.dart';

/// Large snowflakes of 2 x 2 modules and small ones of 1 module in the main part, and snowballs in the accent part.
final ModulesDrawer addSnowflakes = eachTile(big: true, (pens, tile) {
  if (tile.columns == 2) return _addLargeFlake(pens.main);
  if (moduleNoise(tile.x, tile.y, 5) < 0.2) return pens.accent.circle(0, 0, r: 0.44);
  pens.main.circle(0, 0, r: 0.3);
  ShapePen.around(
    6,
    radius: 0.5,
    start: 30,
    draw: (x, y, _) {
      pens.main
        ..stroke((0, 0), (x, y), width: 0.2)
        ..circle(x * 0.92, y * 0.92, r: 0.12);
    },
  );
});

/// Adds a snowflake with 8 arms that fills 2 x 2 modules. Each diagonal arm has a large crystal on the center of a
/// module.
void _addLargeFlake(ShapePen pen) {
  ShapePen.around(
    4,
    radius: 0.92,
    draw: (x, y, _) {
      pen
        ..stroke((0, 0), (x, y), width: 0.17)
        ..circle(x, y, r: 0.11);
    },
  );
  ShapePen.around(
    4,
    radius: 0.7,
    start: 45,
    draw: (x, y, angle) {
      pen
        ..stroke((0, 0), (x * 1.35, y * 1.35), width: 0.2)
        ..ellipse(x, y, rx: 0.36, ry: 0.3, angle: angle);
    },
  );
}

/// Adds a snowflake with 6 arms around the middle of [pen]. Each arm has two short branches.
void addFlake(ShapePen pen, {required double radius, required double width}) {
  ShapePen.around(
    6,
    radius: radius,
    start: 30,
    draw: (x, y, _) {
      pen.stroke((0, 0), (x, y), width: width);
      // The branches go from the middle of the arm to the directions of the arms next to it.
      final (px, py) = (-y * 0.38, x * 0.38);
      pen
        ..stroke((x * 0.52, y * 0.52), (x * 0.8 + px, y * 0.8 + py), width: width * 0.7)
        ..stroke((x * 0.52, y * 0.52), (x * 0.8 - px, y * 0.8 - py), width: width * 0.7);
    },
  );
}

/// A round ring with snowflakes on it, and a large snowflake on a star.
final FinderDrawers snowFinder = finderOf(
  ring: (pens) {
    pens.main.ring();
    ShapePen.around(
      8,
      radius: 3,
      start: 22.5,
      draw: (x, y, _) {
        addFlake(pens.accent.moved(x, y), radius: 0.44, width: 0.13);
      },
    );
  },
  center: (pens) {
    pens.main.star(0, 0, outer: 1.75, inner: 1.4, points: 6);
    addFlake(pens.accent, radius: 1.3, width: 0.26);
  },
);

/// Candy canes for the vertical lines of dark modules, with light stripes, and peppermints for the single modules.
void addCandyCanes(ShapeParts parts, ModuleCells cells, {required double offset, required double size}) =>
    eachModule((pens, cells, {required x, required y}) {
      if (cells.isDark(x, y - 1)) return;
      var rows = 1;
      while (cells.isDark(x, y + rows)) {
        rows++;
      }
      if (rows == 1) return pens.accent.circle(0, 0, r: 0.46);
      const half = 0.42;
      pens.main.rect(-half, -0.48, width: 2 * half, height: (rows - 0.04) / size, r: half);
      for (var row = 1; row < rows; row++) {
        final middle = (row - 0.5) / size;
        pens.detail.polygon([
          (-half, middle + 0.02),
          (half, middle - 0.24),
          (half, middle - 0.02),
          (-half, middle + 0.24),
        ]);
      }
    })(parts, cells, offset: offset, size: size);

/// A ring of candy with light gaps between its stripes, and a peppermint.
final FinderDrawers peppermintFinder = finderOf(
  ring: (pens) => ShapePen.around(
    4,
    radius: 0,
    draw: (_, _, angle) {
      pens.main.arc(0, 0, radius: 3, width: 1, from: angle - 30, to: angle + 30);
      pens.accent.arc(0, 0, radius: 3, width: 1, from: angle + 37, to: angle + 53);
    },
  ),
  center: (pens) {
    pens.main.circle(0, 0, r: 1.5);
    addSwirl(pens.accent, radius: 1.32);
  },
);

/// Adds the 6 curved stripes of a round candy.
void addSwirl(ShapePen pen, {required double radius}) => ShapePen.around(
  6,
  radius: radius,
  draw: (x, y, _) {
    // Each stripe ends 30 degrees after its start. The middle of its two edges is ahead, so the stripe is curved.
    pen.polygon([
      (0, 0),
      (x * 0.62 + y * 0.12, y * 0.62 - x * 0.12),
      (x, y),
      (x * 0.866 - y * 0.5, y * 0.866 + x * 0.5),
      (x * 0.5 - y * 0.24, y * 0.5 + x * 0.24),
    ]);
  },
);

/// Light bulbs in the main part, with caps and a wire in the accent part.
final ModulesDrawer addLights = eachModule((pens, cells, {required x, required y}) {
  pens.main.ellipse(0, 0.07, rx: 0.37, ry: 0.42);
  pens.accent.rect(-0.16, -0.5, width: 0.32, height: 0.2, r: 0.04);
  if (cells.isDark(x + 1, y)) pens.accent.stroke((0, -0.43), (1.1, -0.43), width: 0.12);
});

/// A square wire with bulbs, and a round bauble with a star.
final FinderDrawers garlandFinder = finderOf(
  ring: (pens) {
    _addSquareRing(pens.main, r: 0.9);
    for (final along in const [-3.0, -1.5, 0.0, 1.5]) {
      for (final (x, y) in [(along, -3.0), (3.0, along), (-along, 3.0), (-3.0, -along)]) {
        pens.accent.circle(x, y, r: 0.36);
      }
    }
  },
  center: (pens) {
    pens.main.circle(0, 0, r: 1.5);
    pens.accent.star(0, 0.05, outer: 1.2, inner: 0.52);
  },
);

/// Cookies in the main part with dots of icing in the detail part, and hearts in the accent part.
final ModulesDrawer addGingerbread = eachTile(big: true, wide: true, tall: true, (pens, tile) {
  final (columns, rows) = (tile.columns, tile.rows);
  if (columns * rows == 1) return _addHeart(pens.accent);
  pens.main.rect(-columns / 2, -rows / 2, width: columns * 1.0, height: rows * 1.0, r: 0.32);
  for (final step in const [-0.75, -0.25, 0.25, 0.75]) {
    if (columns == 2 && step.abs() < rows / 2) pens.detail.circle(0, step, r: 0.09);
    if (rows == 2 && step.abs() < columns / 2) pens.detail.circle(step, 0, r: 0.09);
  }
});

void _addHeart(ShapePen pen) => pen
  ..circle(-0.22, -0.13, r: 0.28)
  ..circle(0.22, -0.13, r: 0.28)
  ..polygon(const [(-0.47, 0), (0, -0.2), (0.47, 0), (0, 0.52)]);

/// A cookie with round corners and dots, and a cookie with a heart.
final FinderDrawers cookieFinder = finderOf(
  ring: (pens) {
    _addSquareRing(pens.main, r: 1.5);
    for (final side in const [-3.0, 3.0]) {
      for (final along in const [-1.8, -0.6, 0.6, 1.8]) {
        pens.accent
          ..circle(along, side, r: 0.2)
          ..circle(side, along, r: 0.2);
      }
    }
  },
  center: (pens) {
    pens.main.rect(-1.5, -1.5, width: 3, height: 3, r: 0.6);
    _addHeart(pens.accent.moved(0, 0, scale: 2));
  },
);

/// Adds a square ring with round corners. The radius of the outer corners is [r].
void _addSquareRing(ShapePen pen, {required double r}) => pen
  ..rect(-3.5, -3.5, width: 7, height: 7, r: r)
  ..rect(-2.5, -2.5, width: 5, height: 5, r: r / 2, hole: true);
