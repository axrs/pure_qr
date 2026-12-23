import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_qr/src/logo.dart';

/// A color, as 0xAARRGGBB.
typedef QrColor = int;

/// A color at a position of a gradient, from 0 to 1.
typedef QrColorStop = ({double offset, QrColor color});

/// The paint of the area of a [QrLayer].
///
/// The positions of a gradient are parts of the side of the drawing: (0, 0) is the top left corner, and (1, 1) is the
/// bottom right corner.
sealed class QrFill {
  const QrFill();

  /// One color.
  const factory QrFill.solid(QrColor color) = QrSolidFill;

  /// A gradient on the line from [from] to [to].
  const factory QrFill.linear({
    required ({double x, double y}) from,
    required ({double x, double y}) to,
    required List<QrColorStop> stops,
  }) = QrLinearGradient;

  /// A gradient from the [center] to the circle of [radius].
  const factory QrFill.radial({
    required ({double x, double y}) center,
    required double radius,
    required List<QrColorStop> stops,
  }) = QrRadialGradient;

  /// A color for each cell of a grid, from the top left cell to the right and then down.
  const factory QrFill.cells({
    required ({double x, double y}) origin,
    required double cell,
    required int columns,
    required List<QrColor> colors,
  }) = QrCellColors;
}

/// A [QrFill] of one color.
final class QrSolidFill extends QrFill {
  /// Creates a fill of [color].
  const QrSolidFill(this.color);

  /// The color, as 0xAARRGGBB.
  final QrColor color;
}

/// A [QrFill] that changes color along a line.
final class QrLinearGradient extends QrFill {
  /// Creates a gradient from [from] to [to].
  const QrLinearGradient({required this.from, required this.to, required this.stops});

  /// The start of the line.
  final ({double x, double y}) from;

  /// The end of the line.
  final ({double x, double y}) to;

  /// The colors, in the order of their offsets.
  final List<QrColorStop> stops;
}

/// A [QrFill] that changes color from a center to a circle.
final class QrRadialGradient extends QrFill {
  /// Creates a gradient around [center].
  const QrRadialGradient({required this.center, required this.radius, required this.stops});

  /// The center of the circle.
  final ({double x, double y}) center;

  /// The radius of the circle, as a part of the side of the drawing.
  final double radius;

  /// The colors, in the order of their offsets.
  final List<QrColorStop> stops;
}

enum _Verb { moveTo, lineTo, cubicTo, close }

/// An outline of lines and curves, in modules. The area in the outline uses the nonzero fill rule.
///
/// An outline that goes clockwise adds an area. An outline in it that goes counterclockwise makes a hole.
final class QrPath {
  QrPath._(this._verbs, this._points);

  final List<_Verb> _verbs;
  final Float64List _points;

  /// Returns `true` if the path has no outline.
  bool get isEmpty => _verbs.isEmpty;

  /// Calls a function for each command of the path, in order.
  ///
  /// The arguments of the functions are the same as the arguments of the methods of the `Path` class of Flutter.
  void visit({
    required void Function(double x, double y) moveTo,
    required void Function(double x, double y) lineTo,
    required void Function(double x1, double y1, double x2, double y2, double x, double y) cubicTo,
    required void Function() close,
  }) {
    var i = 0;
    final p = _points;
    for (final verb in _verbs) {
      switch (verb) {
        case .moveTo:
          moveTo(p[i], p[i + 1]);
          i += 2;
        case .lineTo:
          lineTo(p[i], p[i + 1]);
          i += 2;
        case .cubicTo:
          cubicTo(p[i], p[i + 1], p[i + 2], p[i + 3], p[i + 4], p[i + 5]);
          i += 6;
        case .close:
          close();
      }
    }
  }
}

/// A color for each cell of a grid of squares.
///
/// The grid starts at [origin], and each cell has the side [cell]. These values are parts of the side of the drawing,
/// as the positions of a gradient. A point out of the grid is transparent. A style uses one cell for each module.
final class QrCellColors extends QrFill {
  /// Creates a grid of colors.
  const QrCellColors({required this.origin, required this.cell, required this.columns, required this.colors});

  /// The top left corner of the grid.
  final ({double x, double y}) origin;

  /// The side of each cell.
  final double cell;

  /// The number of cells in a row.
  final int columns;

  /// The color of each cell, row after row. The number of rows is the length of [colors] divided by [columns].
  final List<QrColor> colors;

  /// Returns the color of the cell at the position ([x], [y]), as parts of the side of the drawing. Returns 0, which
  /// is transparent, if the position is out of the grid.
  QrColor colorAt(double x, double y) {
    if (columns <= 0 || cell <= 0) return 0;
    final column = ((x - origin.x) / cell).floor();
    final row = ((y - origin.y) / cell).floor();
    final index = row * columns + column;
    if (column < 0 || column >= columns || row < 0 || index >= colors.length) return 0;
    return colors[index];
  }
}

/// The parts of a [QrDrawing] that have one [fill].
final class QrLayer {
  /// Creates a layer.
  const QrLayer({required this.fill, required this.path});

  /// The paint of the area of [path].
  final QrFill fill;

  /// The area of the layer, in modules.
  final QrPath path;
}

/// A styled code as layers of areas, from the bottom to the top. Each unit is one module.
///
/// The drawing is a square of [size] modules, with the quiet zone. Draw [background] first, then each layer in order.
final class QrDrawing {
  /// Creates a drawing.
  const QrDrawing({required this.size, required this.background, required this.layers, this.logo});

  /// The side of the drawing, in modules.
  final double size;

  /// The paint of all the drawing, under the layers, or `null` for no paint.
  final QrFill? background;

  /// The layers, from the bottom to the top.
  final List<QrLayer> layers;

  /// The logo over the layers, or `null` for no logo.
  final QrLogoLayer? logo;
}

/// A logo and its square in a [QrDrawing].
final class QrLogoLayer {
  /// Creates the position of a logo.
  const QrLogoLayer({required this.logo, required this.x, required this.y, required this.side});

  /// The logo.
  final QrLogo logo;

  /// The left edge of the square of the logo, in modules.
  final double x;

  /// The top edge of the square of the logo, in modules.
  final double y;

  /// The side of the square of the logo, in modules. The picture keeps its proportions in the square.
  final double side;
}

/// The radii of the four corners of a rectangle: top left, top right, bottom right and bottom left.
typedef Corners = (double, double, double, double);

/// The part of the radius of a circle that puts the control points of a cubic curve for a quarter circle.
const _kappa = 0.5522847498;

/// Makes a [QrPath] from rectangles, circles and polygons.
final class PathBuilder {
  final List<_Verb> _verbs = [];
  final List<double> _points = [];

  /// Returns the path. Do not use the builder after this.
  QrPath build() => ._(List.unmodifiable(_verbs), Float64List.fromList(_points));

  void _add(_Verb verb, List<double> points) {
    _verbs.add(verb);
    _points.addAll(points);
  }

  /// Adds a polygon through [points]. Give the points clockwise for an area, and counterclockwise for a hole.
  void polygon(List<({double x, double y})> points) {
    for (final (index, point) in points.indexed) {
      _add(index == 0 ? .moveTo : .lineTo, [point.x, point.y]);
    }
    _add(.close, const []);
  }

  /// Adds a circle. If [hole] is `true`, the circle goes counterclockwise.
  void circle({required double cx, required double cy, required double r, bool hole = false}) =>
      rect(x: cx - r, y: cy - r, width: 2 * r, height: 2 * r, corners: (r, r, r, r), hole: hole);

  /// Adds a rectangle with round [corners]. If [hole] is `true`, the rectangle goes counterclockwise.
  void rect({
    required double x,
    required double y,
    required double width,
    required double height,
    Corners corners = (0, 0, 0, 0),
    bool hole = false,
  }) {
    final limit = math.min(width, height) / 2;
    final (tl, tr, br, bl) = corners;
    final r = [tl, tr, br, bl].map((value) => value.clamp(0, limit).toDouble()).toList();
    final (right, bottom) = (x + width, y + height);
    // The arcs of the corners, clockwise from the top left corner: the start, the corner and the end of each arc.
    final arcs = [
      ((x, y + r[0]), (x, y), (x + r[0], y)),
      ((right - r[1], y), (right, y), (right, y + r[1])),
      ((right, bottom - r[2]), (right, bottom), (right - r[2], bottom)),
      ((x + r[3], bottom), (x, bottom), (x, bottom - r[3])),
    ];
    _addCorners(hole ? _reversed(arcs) : arcs);
  }

  /// Adds an ellipse with the radii [rx] and [ry], turned clockwise by [angle] radians.
  void ellipse({required double cx, required double cy, required double rx, required double ry, double angle = 0}) {
    final (cos, sin) = (math.cos(angle), math.sin(angle));
    List<double> at(double x, double y) => [cx + x * rx * cos - y * ry * sin, cy + x * rx * sin + y * ry * cos];
    _add(.moveTo, at(1, 0));
    // A quarter goes from the direction (x, y) to the direction (-y, x), which is clockwise when the y axis goes down.
    for (final (x, y) in const [(1.0, 0.0), (0.0, 1.0), (-1.0, 0.0), (0.0, -1.0)]) {
      _add(.cubicTo, [...at(x - y * _kappa, y + x * _kappa), ...at(-y + x * _kappa, x + y * _kappa), ...at(-y, x)]);
    }
    _add(.close, const []);
  }

  void _addCorners(List<((double, double), (double, double), (double, double))> arcs) {
    for (final (index, (start, corner, end)) in arcs.indexed) {
      _add(index == 0 ? .moveTo : .lineTo, [start.$1, start.$2]);
      if (start != end) {
        _add(.cubicTo, [
          start.$1 + (corner.$1 - start.$1) * _kappa,
          start.$2 + (corner.$2 - start.$2) * _kappa,
          end.$1 + (corner.$1 - end.$1) * _kappa,
          end.$2 + (corner.$2 - end.$2) * _kappa,
          end.$1,
          end.$2,
        ]);
      }
    }
    _add(.close, const []);
  }
}

/// Returns the arcs in the opposite direction.
List<((double, double), (double, double), (double, double))> _reversed(
  List<((double, double), (double, double), (double, double))> arcs,
) => [for (final (start, corner, end) in arcs.reversed) (end, corner, start)];
