import 'package:pure_qr/src/shape_parts.dart';
import 'package:pure_qr/src/shape_pen.dart';

/// Eggs of 2 x 2, 1 x 2 modules and of 1 module in the main part and the accent part, with bands in the detail part.
final ModulesDrawer addEasterEggs = eachTile(big: true, tall: true, (pens, tile) {
  final body = bodyOf(pens, tile);
  final (rx, ry) = (tile.columns * 0.47, tile.rows * 0.49);
  body.egg(0, 0, rx: rx, ry: ry);
  if (tile.rows == 1) return;
  // The bands are between the centers of the modules.
  pens.detail
    ..band(0, 0, rx: rx, ry: ry, top: -0.17, bottom: -0.05)
    ..band(0, 0, rx: rx, ry: ry, top: 0.07, bottom: 0.19);
});

/// A round ring with dots, and an egg with bands.
final FinderDrawers easterEggFinder = finderOf(
  ring: (pens) {
    pens.main.ring();
    ShapePen.around(16, radius: 3, draw: (x, y, _) => pens.accent.circle(x, y, r: 0.24));
  },
  center: (pens) {
    pens.main.egg(0, 0, rx: 1.45, ry: 1.7);
    pens.accent
      ..band(0, 0, rx: 1.45, ry: 1.7, top: -0.85, bottom: -0.45)
      ..band(0, 0, rx: 1.45, ry: 1.7, top: 0.35, bottom: 0.8);
  },
);

/// The heads of bunnies of 2 x 2 modules and of 1 module, with noses in the detail part.
final ModulesDrawer addBunnies = eachTile(big: true, (pens, tile) {
  final pen = bodyOf(pens, tile, accent: 0.3);
  if (tile.columns == 1) {
    pen
      ..ellipse(0, 0.14, rx: 0.42, ry: 0.34)
      ..ellipse(-0.2, -0.24, rx: 0.13, ry: 0.27, angle: -8)
      ..ellipse(0.2, -0.24, rx: 0.13, ry: 0.27, angle: 8);
    return;
  }
  pen
    ..ellipse(0, 0.4, rx: 0.9, ry: 0.6)
    ..ellipse(-0.47, -0.42, rx: 0.29, ry: 0.6, angle: -8)
    ..ellipse(0.47, -0.42, rx: 0.29, ry: 0.6, angle: 8);
  pens.detail
    ..circles(const [(-0.22, 0.24), (0.22, 0.24)], r: 0.075)
    ..polygon(const [(-0.11, 0.46), (0.11, 0.46), (0, 0.6)]);
});

/// A ring of wool, and the print of a paw on a circle.
final FinderDrawers pawFinder = finderOf(
  ring: (pens) {
    pens.main.circle(0, 0, r: 3.35);
    ShapePen.around(20, radius: 3.1, draw: (x, y, _) => pens.main.circle(x, y, r: 0.52));
    pens.main.circle(0, 0, r: 2.5, hole: true);
  },
  center: (pens) {
    pens.main.circle(0, 0, r: 1.55);
    pens.accent
      ..ellipse(0, 0.42, rx: 0.68, ry: 0.55)
      ..circles(const [(-0.82, -0.18), (-0.32, -0.74), (0.32, -0.74), (0.82, -0.18)], r: 0.27);
  },
);

/// Chicks of 2 x 1 modules that look to the side and chicks of 1 module, with beaks in the accent part.
final ModulesDrawer addChicks = eachTile(wide: true, (pens, tile) {
  if (tile.columns == 1) {
    pens.main.circle(-0.04, 0, r: 0.42);
    return pens.accent.polygon(const [(0.28, -0.16), (0.54, 0), (0.28, 0.16)]);
  }
  pens.main
    ..ellipse(-0.3, 0.1, rx: 0.6, ry: 0.4)
    ..circle(0.42, -0.06, r: 0.42)
    ..polygon(const [(-0.98, -0.32), (-0.55, -0.1), (-0.7, 0.25)]);
  pens.accent.polygon(const [(0.78, -0.18), (1.03, 0), (0.78, 0.14)]);
  pens.detail.circle(0.56, -0.24, r: 0.07);
});

/// A nest of twigs, and an egg with a crack.
final FinderDrawers nestFinder = finderOf(
  ring: (pens) {
    pens.main.ring();
    ShapePen.around(
      18,
      radius: 3,
      draw: (x, y, angle) {
        // A twig goes from the inside to the outside, and turns to the left or to the right.
        final turn = (angle / 20).round().isEven ? 0.17 : -0.17;
        final (dx, dy) = (-y * turn, x * turn);
        pens.main.stroke((x * 0.9 - dx, y * 0.9 - dy), (x * 1.18 + dx, y * 1.18 + dy), width: 0.2);
        pens.accent.stroke((x * 0.93 - dx, y * 0.93 - dy), (x * 1.08 + dx, y * 1.08 + dy), width: 0.13);
      },
    );
  },
  center: (pens) {
    pens.main.egg(0, 0, rx: 1.5, ry: 1.62);
    const crack = [(-1.4, -0.1), (-0.95, 0.3), (-0.5, -0.25), (0.0, 0.3), (0.5, -0.25), (0.95, 0.3), (1.4, -0.1)];
    for (var i = 1; i < crack.length; i++) {
      pens.accent.stroke(crack[i - 1], crack[i], width: 0.24, round: true);
    }
  },
);

/// Flowers of 2 x 2 modules and of 1 module in the accent part, and tulips of 1 x 2 modules with a green stem.
///
/// The hearts of the large flowers are in the detail part.
final ModulesDrawer addFlowers = eachTile(big: true, tall: true, (pens, tile) {
  if (tile.rows == 1) return _addBlossom(moduleBody: bodyOf(pens, tile, accent: 0.75));
  if (tile.columns == 1) return _addTulip(pens);
  pens.accent.circle(0, 0, r: 0.45);
  ShapePen.around(
    4,
    radius: 0.62,
    start: 45,
    draw: (x, y, angle) {
      pens.accent.ellipse(x, y, rx: 0.42, ry: 0.36, angle: angle);
    },
  );
  ShapePen.around(
    4,
    radius: 0.66,
    draw: (x, y, angle) {
      pens.main.ellipse(x, y, rx: 0.32, ry: 0.12, angle: angle);
    },
  );
  pens.detail.circle(0, 0, r: 0.2);
});

void _addBlossom({required ShapePen moduleBody}) {
  moduleBody.circle(0, 0, r: 0.26);
  ShapePen.around(5, radius: 0.29, start: -90, draw: (x, y, _) => moduleBody.circle(x, y, r: 0.21));
}

void _addTulip(PartPens pens) {
  pens.main
    ..rect(-0.11, -0.2, width: 0.22, height: 1.18, r: 0.08)
    ..ellipse(-0.2, 0.55, rx: 0.42, ry: 0.15, angle: 55)
    ..ellipse(0.2, 0.55, rx: 0.42, ry: 0.15, angle: -55);
  pens.accent
    ..ellipse(0, -0.45, rx: 0.42, ry: 0.42)
    ..polygon(const [
      (-0.42, -0.98),
      (-0.12, -0.7),
      (0.0, -0.98),
      (0.12, -0.7),
      (0.42, -0.98),
      (0.42, -0.4),
      (-0.42, -0.4),
    ]);
}

/// A chain of daisies, and a daisy with 8 petals.
final FinderDrawers daisyFinder = finderOf(
  ring: (pens) {
    pens.main.ring();
    ShapePen.around(
      12,
      radius: 3,
      draw: (x, y, _) {
        final pen = pens.accent.moved(x, y);
        ShapePen.around(5, radius: 0.22, start: -90, draw: (px, py, _) => pen.circle(px, py, r: 0.17));
      },
    );
  },
  center: (pens) {
    pens.main.circle(0, 0, r: 1.3);
    ShapePen.around(8, radius: 1.12, draw: (x, y, _) => pens.main.circle(x, y, r: 0.45));
    pens.accent.circle(0, 0, r: 0.6);
  },
);

/// Carrots of 1 x 2 modules with leaves in the accent part, and leaves of clover for the single modules.
final ModulesDrawer addCarrots = eachTile(tall: true, (pens, tile) {
  if (tile.rows == 1) {
    pens.accent.circle(0, 0, r: 0.24);
    return ShapePen.around(4, radius: 0.27, start: 45, draw: (x, y, _) => pens.accent.circle(x, y, r: 0.22));
  }
  pens.main
    ..ellipse(0, -0.36, rx: 0.42, ry: 0.3)
    ..mirrored(const [(0, -0.45), (0.42, -0.36), (0.26, 0.6), (0.1, 0.96), (0, 1)]);
  pens.accent
    ..ellipse(0, -0.8, rx: 0.1, ry: 0.22)
    ..ellipse(-0.2, -0.76, rx: 0.09, ry: 0.22, angle: -38)
    ..ellipse(0.2, -0.76, rx: 0.09, ry: 0.22, angle: 38);
  pens.detail
    ..stroke((-0.32, -0.08), (-0.06, -0.04), width: 0.07)
    ..stroke((0.3, 0.1), (0.05, 0.14), width: 0.07);
});

/// A square ring of a basket, and a square of the same basket.
final FinderDrawers basketFinder = finderOf(
  ring: (pens) {
    pens.main.squareRing(r: 0.8);
    for (final along in const [-2.4, -1.2, 0.0, 1.2, 2.4]) {
      for (final side in const [-3.0, 3.0]) {
        pens.accent
          ..rect(along - 0.3, side - 0.36, width: 0.6, height: 0.72, r: 0.12)
          ..rect(side - 0.36, along - 0.3, width: 0.72, height: 0.6, r: 0.12);
      }
    }
  },
  center: (pens) {
    pens.main.rect(-1.5, -1.5, width: 3, height: 3, r: 0.4);
    for (final (x, y) in const [(-1.0, -1.0), (1.0, -1.0), (0.0, 0.0), (-1.0, 1.0), (1.0, 1.0)]) {
      pens.accent.rect(x - 0.42, y - 0.36, width: 0.84, height: 0.72, r: 0.14);
    }
  },
);
