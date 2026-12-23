import 'package:pure_qr/src/drawing.dart';
import 'package:pure_qr/src/emblem_layer.dart';
import 'package:pure_qr/src/halloween_shapes.dart';
import 'package:pure_qr/src/shape_pen.dart';

const _night = 0xFF241A3D;
const _orange = 0xFFE8701A;
const _yellow = 0xFFFFD54A;
const _white = 0xFFFFFFFF;

/// A pumpkin with a face that shines.
List<QrLayer> jackOLantern(EmblemArea area) => [
  emblemLayer(area, 0xFF3F6B2A, (pen) {
    pen
      ..polygon(const [(43, 26), (46, 10), (58, 4), (62, 11), (55, 15), (57, 26)])
      ..ellipse(69, 17, rx: 12, ry: 5, angle: -20);
  }),
  emblemLayer(area, 0xFFB94E0B, (pen) {
    pen
      ..ellipse(25, 59, rx: 23, ry: 33)
      ..ellipse(75, 59, rx: 23, ry: 33);
  }),
  emblemLayer(area, 0xFFD9610F, (pen) {
    pen
      ..ellipse(37, 59, rx: 20, ry: 36)
      ..ellipse(63, 59, rx: 20, ry: 36);
  }),
  emblemLayer(area, _orange, (pen) => pen.ellipse(50, 59, rx: 15, ry: 37)),
  emblemLayer(area, _yellow, _shiningFace),
];

void _shiningFace(ShapePen pen) => pen
  ..polygon(const [(32, 40), (43, 56), (21, 56)])
  ..polygon(const [(68, 40), (79, 56), (57, 56)])
  ..polygon(const [(50, 55), (55, 63), (45, 63)])
  ..polygon(_grin);

const _grin = [
  (17.0, 66.0),
  (32.0, 71.0),
  (38.0, 78.0),
  (44.0, 72.0),
  (56.0, 72.0),
  (62.0, 78.0),
  (68.0, 71.0),
  (83.0, 66.0),
  (70.0, 83.0),
  (60.0, 88.0),
  (55.0, 81.0),
  (45.0, 81.0),
  (40.0, 88.0),
  (30.0, 83.0),
];

/// A friendly ghost in the night.
List<QrLayer> ghost(EmblemArea area) => [
  emblemBoard(area, 0xFF3A2466),
  emblemLayer(area, _yellow, _stars),
  emblemLayer(area, _white, (pen) {
    addGhostBody(pen.moved(50, 50), half: 27, top: -38, bottom: 40);
    pen
      ..ellipse(21, 56, rx: 11, ry: 6, angle: -35)
      ..ellipse(79, 56, rx: 11, ry: 6, angle: 35);
  }),
  emblemLayer(area, _night, (pen) {
    pen
      ..ellipse(40, 39, rx: 4.6, ry: 6.6)
      ..ellipse(60, 39, rx: 4.6, ry: 6.6)
      ..ellipse(50, 57, rx: 6, ry: 7.5);
  }),
  emblemLayer(area, 0xFFF59AB5, (pen) => pen.circles(const [(32, 50), (68, 50)], r: 4)),
];

void _stars(ShapePen pen) => pen
  ..star(17, 20, outer: 7, inner: 3)
  ..star(85, 34, outer: 5.5, inner: 2.4)
  ..star(80, 13, outer: 4, inner: 1.8)
  ..star(12, 82, outer: 4, inner: 1.8);

/// A bat in front of a full moon.
List<QrLayer> bat(EmblemArea area) => [
  emblemBoard(area, _night),
  emblemLayer(area, _yellow, (pen) => pen.circle(50, 48, r: 36)),
  emblemLayer(area, 0xFFF0BE35, (pen) {
    pen
      ..circle(35, 28, r: 6)
      ..circle(66, 24, r: 4)
      ..circle(38, 72, r: 5)
      ..circle(64, 71, r: 6.5);
  }),
  emblemLayer(area, 0xFF17102B, (pen) => addBat(pen.moved(50, 51, scale: 34))),
  emblemLayer(area, 0xFFFF6A3D, (pen) => pen.circles(const [(46.5, 47), (53.5, 47)], r: 1.8)),
];

/// A spider that hangs from a web.
List<QrLayer> spider(EmblemArea area) => [
  emblemBoard(area, 0xFF4A2A7F),
  emblemLayer(area, 0xFFCDBDF0, _web),
  emblemLayer(area, 0xFF120C22, (pen) {
    addSpider(pen.moved(56, 62), body: 14, legs: 31, width: 4);
    pen.circle(56, 45, r: 9);
  }),
  emblemLayer(area, _white, (pen) => pen.circles(const [(52, 43), (60, 43)], r: 3.2)),
  emblemLayer(area, _orange, (pen) => pen.polygon(const [(51, 57), (61, 57), (56, 63), (61, 69), (51, 69), (56, 63)])),
];

void _web(ShapePen pen) {
  for (final end in const [(94.0, 8.0), (80.0, 40.0), (60.0, 62.0), (38.0, 80.0), (8.0, 94.0)]) {
    pen.stroke((8, 8), end, width: 1.8);
  }
  for (final radius in const [22.0, 38.0, 54.0, 70.0]) {
    pen.arc(8, 8, radius: radius, width: 1.8, from: 0, to: 90);
  }
  pen.stroke((56, 1), (56, 40), width: 1.8);
}

/// A piece of candy corn in three colors, with a face.
List<QrLayer> candyCorn(EmblemArea area) => [
  emblemLayer(area, 0xFFF5B81F, (pen) {
    pen
      ..rect(8, 62, width: 84, height: 34, r: 15)
      ..polygon(const [(16.5, 60), (83.5, 60), (91, 76), (9, 76)]);
  }),
  emblemLayer(area, _orange, (pen) => pen.polygon(const [(32, 34), (68, 34), (82.4, 62), (17.6, 62)])),
  emblemLayer(area, 0xFFF3E4CC, (pen) {
    pen
      ..circle(50, 15, r: 11)
      ..polygon(const [(40, 10.5), (60, 10.5), (70, 38), (30, 38)]);
  }),
  emblemLayer(area, 0xFF33221C, (pen) {
    pen
      ..circles(const [(40, 53), (60, 53)], r: 4)
      ..arc(50, 57, radius: 8, width: 3, from: 20, to: 160);
  }),
];
