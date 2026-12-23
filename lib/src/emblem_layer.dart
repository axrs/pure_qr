import 'package:pure_qr/src/drawing.dart';
import 'package:pure_qr/src/shape_pen.dart';

/// The square of an emblem in a drawing: its top left corner and its side, in modules.
typedef EmblemArea = ({double x, double y, double side});

/// Returns a layer of [color] with the areas that [draw] adds.
///
/// The pen draws in a square of 100 x 100 units, which is the square of the emblem. (0, 0) is its top left corner.
QrLayer emblemLayer(EmblemArea area, QrColor color, void Function(ShapePen pen) draw) {
  final builder = PathBuilder();
  draw(ShapePen(builder, x: area.x, y: area.y, scale: area.side / 100));
  return QrLayer(fill: .solid(color), path: builder.build());
}

/// Returns a layer that fills the square of the emblem with [color], with round corners.
QrLayer emblemBoard(EmblemArea area, QrColor color) =>
    emblemLayer(area, color, (pen) => pen.rect(0, 0, width: 100, height: 100, r: 20));
