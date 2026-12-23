import 'package:pure_qr/src/drawing.dart';
import 'package:pure_qr/src/emblem_layer.dart';
import 'package:pure_qr/src/shape_pen.dart';

const _red = 0xFFC62828;
const _gold = 0xFFF2B632;
const _white = 0xFFFFFFFF;
const _green = 0xFF14693F;

/// A tree with a star and baubles.
List<QrLayer> christmasTree(EmblemArea area) => [
  emblemLayer(area, 0xFF6D4326, (pen) => pen.rect(43, 82, width: 14, height: 18, r: 2)),
  emblemLayer(area, 0xFF0F5132, (pen) => pen.polygon(const [(50, 50), (92, 88), (8, 88)])),
  emblemLayer(area, _green, (pen) => pen.polygon(const [(50, 30), (83, 66), (17, 66)])),
  emblemLayer(area, 0xFF1B8050, (pen) => pen.polygon(const [(50, 10), (73, 44), (27, 44)])),
  emblemLayer(area, _red, (pen) {
    pen
      ..circle(41, 38, r: 4.5)
      ..circle(62, 58, r: 5)
      ..circle(28, 80, r: 5.5)
      ..circle(57, 79, r: 5.5);
  }),
  emblemLayer(area, _gold, (pen) {
    pen
      ..star(50, 11, outer: 13, inner: 5.5)
      ..circle(57, 34, r: 3.5)
      ..circle(37, 59, r: 4.5)
      ..circle(43, 72, r: 4.5)
      ..circle(75, 80, r: 5);
  }),
];

/// A snowman with a hat and a scarf, on a night with snow.
List<QrLayer> snowman(EmblemArea area) => [
  emblemBoard(area, 0xFF12406F),
  emblemLayer(area, _white, (pen) {
    pen
      ..circle(50, 68, r: 23)
      ..circle(50, 37, r: 16)
      ..rect(8, 84, width: 84, height: 9, r: 4.5)
      ..circles(const [(14, 20), (84, 14), (20, 48), (86, 42), (12, 70), (80, 66), (72, 26), (28, 10)], r: 2.4);
  }),
  emblemLayer(area, 0xFF1B1B26, _snowmanCoal),
  emblemLayer(area, _red, _snowmanScarf),
  emblemLayer(area, 0xFFF57C00, (pen) => pen.polygon(const [(49, 37), (66, 41), (49, 43)])),
];

void _snowmanCoal(ShapePen pen) => pen
  ..rect(32, 20, width: 36, height: 5, r: 2)
  ..rect(38, 5, width: 24, height: 17, r: 2)
  ..circles(const [(44, 34), (56, 34)], r: 2.4)
  ..circles(const [(50, 64), (50, 75)], r: 2.8);

void _snowmanScarf(ShapePen pen) => pen
  ..rect(34, 48, width: 32, height: 7, r: 3.5)
  ..rect(57, 50, width: 8, height: 19, r: 3)
  ..rect(38, 16, width: 24, height: 4);

/// A candy cane with stripes and a green bow.
List<QrLayer> candyCane(EmblemArea area) => [
  emblemLayer(area, _red, (pen) {
    pen
      ..rect(56, 30, width: 17, height: 65, r: 8)
      ..rect(56, 26, width: 17, height: 20)
      ..arc(45.5, 27, radius: 19, width: 17, from: 170, to: 360)
      ..circle(26.8, 30.5, r: 8.5);
  }),
  emblemLayer(area, _white, (pen) {
    for (final y in const [32.0, 48.0, 76.0]) {
      pen.polygon([(56, y + 9), (73, y), (73, y + 7), (56, y + 16)]);
    }
    for (final angle in const [205.0, 250.0, 295.0, 338.0]) {
      pen.arc(45.5, 27, radius: 19, width: 17, from: angle, to: angle + 18);
    }
  }),
  emblemLayer(area, _green, (pen) => _bow(pen, 64, 66, half: 27)),
  emblemLayer(area, 0xFF0B4A2B, (pen) => pen.circle(64, 66, r: 6)),
];

/// A golden bell with a red bow and holly.
List<QrLayer> bell(EmblemArea area) => [
  emblemLayer(area, 0xFF7A4A00, (pen) => pen.circle(50, 88, r: 9)),
  emblemLayer(area, 0xFFD9971A, (pen) {
    pen
      ..circle(50, 44, r: 25)
      ..polygon(const [(25, 44), (75, 44), (86, 78), (14, 78)])
      ..rect(9, 74, width: 82, height: 12, r: 6);
  }),
  emblemLayer(area, 0xFFFFE08A, (pen) {
    pen
      ..stroke((34, 48), (29, 69), width: 6, round: true)
      ..stroke((18, 80), (82, 80), width: 2.5, round: true);
  }),
  emblemLayer(area, _green, (pen) {
    pen
      ..ellipse(28, 28, rx: 18, ry: 7.5, angle: 25)
      ..ellipse(72, 28, rx: 18, ry: 7.5, angle: -25);
  }),
  emblemLayer(area, _red, (pen) => _bow(pen, 50, 16, half: 25)),
  emblemLayer(area, 0xFF8E1414, (pen) => pen.circle(50, 16, r: 6)),
];

void _bow(ShapePen pen, double x, double y, {required double half}) {
  final height = half * 0.46;
  pen
    ..polygon([(x - half, y - height), (x, y), (x - half, y + height)])
    ..polygon([(x + half, y - height), (x + half, y + height), (x, y)]);
}

/// A cookie of a small man, with icing and buttons.
List<QrLayer> gingerbreadMan(EmblemArea area) => [
  emblemLayer(area, 0xFFA65F24, (pen) {
    pen
      ..circle(50, 22, r: 20)
      ..rect(10, 40, width: 80, height: 18, r: 9)
      ..ellipse(50, 58, rx: 19, ry: 23)
      ..stroke((43, 68), (31, 88), width: 20, round: true)
      ..stroke((57, 68), (69, 88), width: 20, round: true);
  }),
  emblemLayer(area, 0xFFFFF6E5, _icing),
  emblemLayer(area, _red, (pen) => pen.circles(const [(50, 47), (50, 58), (50, 69)], r: 3.6)),
];

void _icing(ShapePen pen) => pen
  ..circles(const [(43, 18), (57, 18)], r: 3)
  ..arc(50, 21, radius: 10, width: 2.8, from: 25, to: 155)
  ..stroke((20, 42), (20, 56), width: 3, round: true)
  ..stroke((80, 42), (80, 56), width: 3, round: true)
  ..stroke((26, 80), (41, 88), width: 3, round: true)
  ..stroke((74, 80), (59, 88), width: 3, round: true);
