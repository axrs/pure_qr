import 'package:pure_qr/src/christmas_shapes.dart' show addSwirl;
import 'package:pure_qr/src/module_cells.dart';
import 'package:pure_qr/src/shape_parts.dart';
import 'package:pure_qr/src/shape_pen.dart';

/// Pumpkins of 1 module, and pumpkins with a face of 2 x 2 modules.
///
/// The stems are in the accent part, and the faces are in the detail part.
final ModulesDrawer addPumpkins = eachTile(big: true, (pens, tile) {
  if (tile.columns == 1) {
    _addPumpkin(pens.main.moved(0, 0.06, scale: 0.46));
    return pens.accent.rect(-0.08, -0.5, width: 0.16, height: 0.2, r: 0.04);
  }
  _addPumpkin(pens.main.moved(0, 0.12, scale: 0.95));
  pens.accent.stroke((0, -0.66), (0.1, -0.97), width: 0.2);
  // The face is between the centers of the modules.
  pens.detail
    ..polygon(const [(-0.24, -0.27), (-0.1, 0), (-0.38, 0)])
    ..polygon(const [(0.24, -0.27), (0.38, 0), (0.1, 0)])
    ..polygon(const [(-0.33, 0.2), (-0.12, 0.28), (0, 0.22), (0.12, 0.28), (0.33, 0.2), (0.16, 0.5), (-0.16, 0.5)]);
});

/// Adds a pumpkin with 3 ribs, 2 units wide and almost 1.8 units high.
void _addPumpkin(ShapePen pen) => pen
  ..ellipse(-0.45, 0, rx: 0.55, ry: 0.8)
  ..ellipse(0.45, 0, rx: 0.55, ry: 0.8)
  ..ellipse(0, 0, rx: 0.5, ry: 0.88);

/// A ring of vines with leaves, and a pumpkin with ribs.
final FinderDrawers pumpkinFinder = finderOf(
  ring: (pens) {
    pens.main.ring();
    ShapePen.around(
      10,
      radius: 3.05,
      draw: (x, y, angle) {
        pens.accent
          ..ellipse(x, y, rx: 0.5, ry: 0.22, angle: angle + 45)
          ..ellipse(x, y, rx: 0.5, ry: 0.22, angle: angle + 115);
      },
    );
  },
  center: (pens) {
    _addPumpkin(pens.main.moved(0, 0.05, scale: 1.65));
    pens.accent
      ..arc(1.1, 0.05, radius: 1.5, width: 0.16, from: 135, to: 225)
      ..arc(-1.1, 0.05, radius: 1.5, width: 0.16, from: -45, to: 45);
  },
);

/// Ghosts of 1 x 2 modules and of 1 module, with eyes in the detail part.
final ModulesDrawer addGhosts = eachTile(tall: true, (pens, tile) {
  final pen = bodyOf(pens, tile, accent: 0.35);
  final (top, bottom) = (0.04 - tile.rows / 2, tile.rows / 2 - 0.04);
  addGhostBody(pen, half: 0.44, top: top, bottom: bottom);
  final eyes = tile.rows == 1 ? -0.2 : -0.17;
  pens.detail.circles([(-0.17, eyes), (0.17, eyes)], r: 0.085);
});

/// Adds a ghost: a round head, and a body with 3 round parts at its lower edge.
void addGhostBody(ShapePen pen, {required double half, required double top, required double bottom}) {
  final foot = half / 3;
  pen
    ..circle(0, top + half, r: half)
    ..rect(-half, top + half, width: 2 * half, height: bottom - foot - top - half)
    ..circles([(-2 * foot, bottom - foot), (0, bottom - foot), (2 * foot, bottom - foot)], r: foot);
}

/// A ring of mist, and a ghost.
final FinderDrawers mistFinder = finderOf(
  ring: (pens) {
    pens.main.ring();
    ShapePen.around(
      6,
      radius: 3,
      draw: (x, y, angle) {
        pens.main.circle(x * 1.05, y * 1.05, r: 0.52);
        pens.accent
          ..arc(0, 0, radius: 3.18, width: 0.17, from: angle, to: angle + 38)
          ..arc(0, 0, radius: 2.82, width: 0.17, from: angle + 22, to: angle + 54);
      },
    );
  },
  center: (pens) {
    addGhostBody(pens.main, half: 1.5, top: -1.65, bottom: 1.65);
    pens.accent
      ..circles(const [(-0.55, -0.45), (0.55, -0.45)], r: 0.3)
      ..ellipse(0, 0.35, rx: 0.28, ry: 0.36);
  },
);

/// Bats of 2 x 1 modules and of 1 module, and full moons in the accent part.
final ModulesDrawer addBats = eachTile(wide: true, (pens, tile) {
  if (tile.columns == 2) return addBat(pens.main);
  if (moduleNoise(tile.x, tile.y, 5) < 0.45) return pens.accent.circle(0, 0, r: 0.42);
  addBat(pens.main.moved(0, 0, scale: 0.56));
  pens.main.circle(0, 0, r: 0.25);
});

/// Adds a bat that is almost 2 units wide and 1 unit high.
void addBat(ShapePen pen) => pen
  ..mirrored(const [
    (0, -0.22),
    (0.08, -0.24),
    (0.14, -0.44),
    (0.22, -0.18),
    (0.42, -0.42),
    (0.98, -0.3),
    (0.82, 0.02),
    (0.78, 0.3),
    (0.6, 0.18),
    (0.42, 0.36),
    (0.24, 0.24),
    (0, 0.48),
  ]);

/// The rim of the moon with craters, and a bat on a full moon.
final FinderDrawers moonFinder = finderOf(
  ring: (pens) {
    pens.main.ring();
    ShapePen.around(
      9,
      radius: 3,
      start: 12,
      draw: (x, y, angle) {
        pens.accent
          ..circle(x, y, r: 0.3)
          ..circle(x * 1.08 - y * 0.16, y * 1.08 + x * 0.16, r: 0.13);
      },
    );
  },
  center: (pens) {
    pens.main.circle(0, 0, r: 1.55);
    addBat(pens.accent.moved(0, 0, scale: 1.35));
  },
);

/// Spiders in the main part, on threads in the accent part.
final ModulesDrawer addSpiders = eachModule((pens, cells, {required x, required y}) {
  addSpider(pens.main, body: 0.32, legs: 0.5, width: 0.09);
  // A thread goes to the next spider above.
  if (cells.isDark(x, y - 1)) pens.accent.rect(-0.06, -1, width: 0.12, height: 0.8);
});

/// Adds a spider with 8 legs around the middle of [pen].
void addSpider(ShapePen pen, {required double body, required double legs, required double width}) {
  pen.circle(0, 0, r: body);
  for (final (kneeX, kneeY, footX, footY) in const [
    (0.72, -0.62, 0.86, -1.0),
    (0.86, -0.28, 1.0, -0.5),
    (0.86, 0.2, 1.0, 0.45),
    (0.72, 0.56, 0.8, 1.0),
  ]) {
    for (final side in [-legs, legs]) {
      final knee = (kneeX * side, kneeY * legs);
      pen
        ..stroke((0, 0), knee, width: width)
        ..stroke(knee, (footX * side, footY * legs), width: width);
    }
  }
}

/// A web with threads, and a spider on a circle.
final FinderDrawers webFinder = finderOf(
  ring: (pens) {
    pens.main
      ..star(0, 0, outer: 3.8, inner: 3.42, points: 8)
      ..circle(0, 0, r: 2.5, hole: true);
    ShapePen.around(
      8,
      radius: 1,
      start: -90,
      draw: (x, y, _) {
        pens.accent.stroke((x * 2.5, y * 2.5), (x * 3.7, y * 3.7), width: 0.14);
      },
    );
    pens.accent
      ..arc(0, 0, radius: 2.8, width: 0.12, from: 0, to: 360)
      ..arc(0, 0, radius: 3.18, width: 0.12, from: 0, to: 360);
  },
  center: (pens) {
    pens.main.circle(0, 0, r: 1.55);
    addSpider(pens.accent, body: 0.55, legs: 1.2, width: 0.17);
  },
);

/// Candies in paper of 2 x 1 modules, candy corn of 1 x 2 modules, and round candies of 1 module.
///
/// The colors change between the main part and the accent part. The stripes are in the detail part.
final ModulesDrawer addCandies = eachTile(wide: true, tall: true, (pens, tile) {
  final pen = bodyOf(pens, tile);
  if (tile.rows == 2) return _addCandyCorn(pens);
  if (tile.columns == 1) return pen.circle(0, 0, r: 0.44);
  pen
    ..ellipse(0, 0, rx: 0.68, ry: 0.42)
    ..polygon(const [(-0.96, -0.36), (-0.5, -0.05), (-0.5, 0.05), (-0.96, 0.36)])
    ..polygon(const [(0.96, -0.36), (0.96, 0.36), (0.5, 0.05), (0.5, -0.05)]);
  pens.detail
    ..stroke((-0.18, 0.3), (-0.02, -0.34), width: 0.09)
    ..stroke((0.02, 0.34), (0.18, -0.3), width: 0.09);
});

void _addCandyCorn(PartPens pens) {
  pens.accent.mirrored(const [(0, -0.98), (0.14, -0.95), (0.33, -0.1), (0, -0.1)]);
  pens.detail.mirrored(const [(0, -0.12), (0.325, -0.12), (0.37, 0.08), (0, 0.08)]);
  pens.main
    ..mirrored(const [(0, 0.06), (0.365, 0.06), (0.46, 0.7), (0, 0.7)])
    ..rect(-0.46, 0.5, width: 0.92, height: 0.44, r: 0.2);
}

/// A ring of candy with slanted stripes, and a lollipop.
final FinderDrawers lollipopFinder = finderOf(
  ring: (pens) {
    pens.main.ring();
    ShapePen.around(
      12,
      radius: 1,
      draw: (x, y, _) {
        // The outer end of a stripe is 12 degrees ahead of its inner end.
        final (ox, oy) = (x * 0.978 - y * 0.208, y * 0.978 + x * 0.208);
        pens.accent.stroke((x * 2.56, y * 2.56), (ox * 3.44, oy * 3.44), width: 0.55);
      },
    );
  },
  center: (pens) {
    pens.main.circle(0, 0, r: 1.55);
    addSwirl(pens.accent, radius: 1.4);
  },
);
