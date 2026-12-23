import 'package:pure_qr/src/drawing.dart';
import 'package:pure_qr/src/shape_paths.dart';

/// A ready-made picture for the middle of a styled code.
///
/// An emblem is a drawing and not pixels. It is sharp at each size, in SVG, in pixels and in a PNG file.
enum QrEmblem {
  /// A Christmas tree with a star and baubles.
  christmasTree,
}

/// The square of an emblem in a drawing: its top left corner and its side, in modules.
typedef EmblemArea = ({double x, double y, double side});

/// Returns the layers of [emblem] in [area], from the bottom to the top.
List<QrLayer> emblemLayers(QrEmblem emblem, EmblemArea area) => switch (emblem) {
  .christmasTree => _christmasTree(area),
};

/// Draws in a square of 100 x 100 units, which is the square of an emblem.
final class _Pen {
  _Pen(this._area);

  final EmblemArea _area;
  final PathBuilder _builder = PathBuilder();

  double _x(double value) => _area.x + value * _area.side / 100;

  double _y(double value) => _area.y + value * _area.side / 100;

  double _length(double value) => value * _area.side / 100;

  /// Adds a rectangle with round corners of radius [r].
  void rect(double left, double top, {required double width, required double height, double r = 0}) {
    final radius = _length(r);
    _builder.rect(
      x: _x(left),
      y: _y(top),
      width: _length(width),
      height: _length(height),
      corners: (radius, radius, radius, radius),
    );
  }

  /// Adds a circle of radius [r].
  void circle(double cx, double cy, {required double r}) => _builder.circle(cx: _x(cx), cy: _y(cy), r: _length(r));

  /// Adds a polygon. The points go clockwise.
  void polygon(List<(double, double)> points) =>
      _builder.polygon([for (final (px, py) in points) (x: _x(px), y: _y(py))]);

  /// Adds a star with 5 points.
  void star(double cx, double cy, {required double outer}) =>
      addShape(_builder, starPoints(cx: _x(cx), cy: _y(cy), outer: _length(outer), inner: _length(0.42 * outer)));

  QrLayer layer(QrFill fill) => .new(fill: fill, path: _builder.build());
}

/// Returns a layer with the [fill], and the areas that [draw] adds.
QrLayer _layer(EmblemArea area, QrFill fill, void Function(_Pen pen) draw) {
  final pen = _Pen(area);
  draw(pen);
  return pen.layer(fill);
}

List<QrLayer> _christmasTree(EmblemArea area) => [
  _layer(area, const .solid(0xFF6D4326), (pen) => pen.rect(43, 82, width: 14, height: 18, r: 2)),
  _layer(area, const .solid(0xFF0F5132), (pen) => pen.polygon(const [(50, 50), (92, 88), (8, 88)])),
  _layer(area, const .solid(0xFF14693F), (pen) => pen.polygon(const [(50, 30), (83, 66), (17, 66)])),
  _layer(area, const .solid(0xFF1B8050), (pen) => pen.polygon(const [(50, 10), (73, 44), (27, 44)])),
  _layer(area, const .solid(0xFFC62828), (pen) {
    pen
      ..circle(41, 38, r: 4.5)
      ..circle(62, 58, r: 5)
      ..circle(28, 80, r: 5.5)
      ..circle(57, 79, r: 5.5);
  }),
  _layer(area, const .solid(0xFFF2B632), (pen) {
    pen
      ..star(50, 11, outer: 13)
      ..circle(57, 34, r: 3.5)
      ..circle(37, 59, r: 4.5)
      ..circle(43, 72, r: 4.5)
      ..circle(75, 80, r: 5);
  }),
];
