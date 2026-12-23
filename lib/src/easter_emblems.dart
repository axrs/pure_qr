import 'package:pure_qr/src/drawing.dart';
import 'package:pure_qr/src/emblem_layer.dart';
import 'package:pure_qr/src/shape_pen.dart';

const _violet = 0xFF7B3FA0;
const _pink = 0xFFE86A9A;
const _teal = 0xFF1C9A8C;
const _yellow = 0xFFFFD34D;
const _cream = 0xFFFFF4DC;
const _orange = 0xFFF08A1D;
const _green = 0xFF2F7D3A;
const _dark = 0xFF33221C;

/// An egg with bands, zigzags and dots.
List<QrLayer> easterEgg(EmblemArea area) => [
  emblemLayer(area, _violet, (pen) => pen.egg(50, 50, rx: 38, ry: 48)),
  emblemLayer(area, _pink, (pen) {
    pen
      ..band(50, 50, rx: 38, ry: 48, top: -30, bottom: -16)
      ..band(50, 50, rx: 38, ry: 48, top: 18, bottom: 32);
  }),
  emblemLayer(area, _yellow, (pen) {
    for (var x = 20.0; x < 76; x += 10) {
      pen
        ..stroke((x, 55), (x + 5, 46), width: 4, round: true)
        ..stroke((x + 5, 46), (x + 10, 55), width: 4, round: true);
    }
    pen.circles(const [(38, 10.5), (50, 9), (62, 10.5), (38, 89), (50, 91), (62, 89)], r: 2.8);
  }),
  emblemLayer(area, _cream, (pen) {
    pen
      ..circles(const [(31, 27), (43.5, 27), (56.5, 27), (69, 27)], r: 3.6)
      ..circles(const [(25, 75), (37.5, 75), (50, 75), (62.5, 75), (75, 75)], r: 3.6);
  }),
];

/// The face of a bunny with long ears.
List<QrLayer> bunny(EmblemArea area) => [
  emblemLayer(area, 0xFF9C7B68, (pen) {
    _ears(pen, rx: 11.5, ry: 25);
    pen.ellipse(50, 64, rx: 33, ry: 28);
  }),
  emblemLayer(area, 0xFFF7B6CB, (pen) {
    _ears(pen, rx: 5.5, ry: 17);
    pen.circles(const [(27, 70), (73, 70)], r: 5);
  }),
  emblemLayer(area, _cream, (pen) {
    pen.circles(const [(43, 74), (57, 74)], r: 10);
    pen.rect(45, 80, width: 10, height: 8, r: 2);
  }),
  emblemLayer(area, _dark, (pen) {
    pen.circles(const [(37, 57), (63, 57)], r: 4.2);
    pen.stroke((50, 80), (50, 84), width: 1.6);
  }),
  emblemLayer(area, _pink, (pen) => pen.polygon(const [(44, 66), (56, 66), (50, 73)])),
];

void _ears(ShapePen pen, {required double rx, required double ry}) => pen
  ..ellipse(34, 26, rx: rx, ry: ry, angle: -8)
  ..ellipse(66, 26, rx: rx, ry: ry, angle: 8);

/// A chick that comes out of an egg.
List<QrLayer> chick(EmblemArea area) => [
  emblemLayer(area, 0xFFF9BF25, _chickBody),
  emblemLayer(area, 0xFF5CB8C4, (pen) {
    pen
      ..polygon(_crackedEdge)
      ..polygon(_halfEgg);
  }),
  emblemLayer(area, _cream, (pen) => pen.circles(const [(28, 74), (50, 74), (72, 74), (39, 85), (61, 85)], r: 3.8)),
  emblemLayer(area, _dark, (pen) => pen.circles(const [(39, 36), (61, 36)], r: 3.8)),
  emblemLayer(area, 0xFFE8641B, (pen) => pen.polygon(const [(42, 42), (58, 42), (50, 51)])),
];

void _chickBody(ShapePen pen) => pen
  ..circle(50, 40, r: 28)
  ..ellipse(20, 54, rx: 13, ry: 6, angle: 35)
  ..ellipse(80, 54, rx: 13, ry: 6, angle: -35)
  ..ellipse(50, 9, rx: 3, ry: 7)
  ..ellipse(43, 11, rx: 3, ry: 7, angle: -28)
  ..ellipse(57, 11, rx: 3, ry: 7, angle: 28)
  ..rect(25, 42, width: 50, height: 30);

const _crackedEdge = [
  (12.0, 62.0),
  (22.0, 54.0),
  (32.0, 64.0),
  (41.0, 54.0),
  (50.0, 64.0),
  (59.0, 54.0),
  (68.0, 64.0),
  (78.0, 54.0),
  (88.0, 62.0),
  (88.0, 68.0),
  (12.0, 68.0),
];

const _halfEgg = [
  (88.0, 66.0),
  (85.0, 78.0),
  (76.0, 89.0),
  (64.0, 95.5),
  (50.0, 98.0),
  (36.0, 95.5),
  (24.0, 89.0),
  (15.0, 78.0),
  (12.0, 66.0),
];

/// Three tulips with leaves.
List<QrLayer> tulips(EmblemArea area) => [
  emblemLayer(
    area,
    _green,
    (pen) => pen
      ..stroke((50, 40), (50, 95), width: 5, round: true)
      ..stroke((23, 52), (46, 95), width: 5, round: true)
      ..stroke((77, 52), (54, 95), width: 5, round: true)
      ..ellipse(31, 82, rx: 20, ry: 6, angle: 38)
      ..ellipse(69, 82, rx: 20, ry: 6, angle: -38),
  ),
  emblemLayer(area, 0xFFD6336C, (pen) => _bloom(pen, 50, 26, scale: 1.2)),
  emblemLayer(area, _orange, (pen) => _bloom(pen, 21, 42, scale: 1)),
  emblemLayer(area, _violet, (pen) => _bloom(pen, 79, 42, scale: 1)),
];

void _bloom(ShapePen pen, double x, double y, {required double scale}) => pen.moved(x, y, scale: scale)
  ..ellipse(0, 4, rx: 15, ry: 13)
  ..polygon(const [(-15, -17), (-7, -8), (0, -19), (7, -8), (15, -17), (15, 4), (-15, 4)]);

/// A basket with eggs and a handle.
List<QrLayer> easterBasket(EmblemArea area) => [
  emblemLayer(area, 0xFF9A5B22, (pen) => pen.arc(50, 52, radius: 36, width: 7, from: 180, to: 360)),
  emblemLayer(area, _green, (pen) {
    for (var x = 14.0; x <= 82; x += 7.5) {
      pen.polygon([(x - 4, 64), (x, 42), (x + 5, 64)]);
    }
  }),
  emblemLayer(area, _pink, (pen) => pen.egg(30, 47, rx: 12, ry: 16)),
  emblemLayer(area, _teal, (pen) => pen.egg(70, 47, rx: 12, ry: 16)),
  emblemLayer(area, _yellow, (pen) => pen.egg(50, 43, rx: 13, ry: 17)),
  emblemLayer(area, 0xFF9A5B22, (pen) {
    pen.rect(6, 56, width: 88, height: 10, r: 5);
    pen.polygon(const [(11, 64), (89, 64), (79, 96), (21, 96)]);
  }),
  emblemLayer(area, 0xFFD79A4F, _weave),
];

void _weave(ShapePen pen) {
  for (final (row, y) in const [69.0, 78.0, 87.0].indexed) {
    for (var x = 24.0 + 7 * (row % 2); x <= 66; x += 14) {
      pen.rect(x, y, width: 9, height: 5.5, r: 2);
    }
  }
}
