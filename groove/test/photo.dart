import 'dart:math';
import 'dart:typed_data';

import 'package:groove/groove.dart';

/// Settings of a simulated photo.
typedef Shot = ({
  double diameter,
  double tilt,
  double blur,
  double noise,
  double lens,
  double curl,
  double dirt,
  double offset,
});

/// A good photo with a disc of 1000 pixels.
const Shot goodShot = (diameter: 1000, tilt: 0.3, blur: 1, noise: 4, lens: 0, curl: 0, dirt: 0, offset: 0);

/// Whether there is ink at a point of a disc with the radius 1.
typedef Ink = bool Function(double x, double y);

/// Draws a printed disc as a camera sees it, from a direction that [seed] chooses.
///
/// The paper is white, with dark text below the disc, on a gray table. The light is not even.
GrayImage takePhoto(Ink isInk, Shot shot, int seed) {
  final random = Random(seed);
  final height = (shot.diameter * 1.25).round();
  final width = (height * 1.3).round();
  final tilt = shot.tilt;
  final direction = random.nextDouble() * 2 * pi;
  final roll = random.nextDouble() * 2 * pi;
  final cx = width / 2 + shot.offset * shot.diameter;
  final cy = height / 2;
  final values = Float64List(width * height);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      var sum = 0.0;
      for (var s = 0; s < 9; s++) {
        var u = (x + (s % 3 + 0.5) / 3 - cx) / (shot.diameter / 2);
        var v = (y + (s ~/ 3 + 0.5) / 3 - cy) / (shot.diameter / 2);
        final bend = 1 + shot.lens * (u * u + v * v);
        u *= bend;
        v *= bend;
        // The ray of the camera meets the tilted paper, 6 units away.
        final ca = cos(direction), sa = sin(direction);
        final p = u * ca + v * sa, q = -u * sa + v * ca;
        final t = 1 / (cos(tilt) - p / 6 * sin(tilt));
        final a = p * t, b = q * (1 + a * sin(tilt) / 6);
        var px = a * cos(roll) - b * sin(roll);
        final py = a * sin(roll) + b * cos(roll);
        // The paper is a part of a pipe. The camera sees less of the sides.
        if (shot.curl > 0) px = asin((px * shot.curl).clamp(-1, 1)) / shot.curl;
        sum += _light(isInk, px, py, shot.dirt);
      }
      values[y * width + x] = sum / 9 * (1 - 0.25 * x / width);
    }
  }
  return _develop(values, width, height, shot, random);
}

double _light(Ink isInk, double x, double y, double dirt) {
  if (dirt > 0 && pow(x - 0.55, 2) + pow(y - 0.2, 2) < dirt * dirt) return 95;
  if (x.abs() > 1.25 || y.abs() > 1.2) return 120;
  if (y > 1.1 && y < 1.15 && x.abs() < 0.7 && (x * 40).floor().isEven) return 40;
  return isInk(x, y) ? 35 : 228;
}

/// Prints a [disc] with a [width] in millimeters.
///
/// The [spread] is the average distance, in millimeters, that the ink flows into the paper. It is different at each dot.
Ink printDisc(GrooveDisc disc, {double width = 100, int dpi = 600, double spread = 0.01, int seed = 1}) {
  final dot = 25.4 / dpi / (width / 2);
  final reach = spread / (width / 2);
  final center = (1.03 / dot).ceil();
  final side = 2 * center + 1;
  final random = Random(seed);
  bool isDot(int i, int j) => disc.isInk((i - center) * dot, (j - center) * dot);
  // Each dot has 3 x 3 cells, so that the ink can cover a part of the next dot.
  final cells = Uint8List(9 * side * side);
  final cell = dot / 3;
  void put(int i, int j) {
    final flow = reach * (0.4 + 1.2 * random.nextDouble());
    final count = (1.5 + flow / cell).ceil();
    for (var y = -count; y <= count; y++) {
      for (var x = -count; x <= count; x++) {
        final dx = max(0, x.abs() - 1) * cell, dy = max(0, y.abs() - 1) * cell;
        if (dx * dx + dy * dy > flow * flow + 1e-12) continue;
        final column = 3 * i + 1 + x, row = 3 * j + 1 + y;
        if (column < 0 || row < 0 || column >= 3 * side || row >= 3 * side) continue;
        cells[row * 3 * side + column] = 1;
      }
    }
  }

  for (var j = 0; j < side; j++) {
    for (var i = 0; i < side; i++) {
      if (isDot(i, j)) put(i, j);
    }
  }
  return (x, y) {
    final column = ((x / dot + center + 0.5) * 3).floor(), row = ((y / dot + center + 0.5) * 3).floor();
    if (column < 0 || row < 0 || column >= 3 * side || row >= 3 * side) return false;
    return cells[row * 3 * side + column] == 1;
  };
}

GrayImage _develop(Float64List values, int width, int height, Shot shot, Random random) {
  final reach = (3 * shot.blur).ceil();
  final kernel = [
    for (var i = -reach; i <= reach; i++) shot.blur == 0 ? 1.0 : exp(-i * i / (2 * shot.blur * shot.blur)),
  ];
  final total = kernel.fold(0.0, (a, b) => a + b);
  var now = values;
  for (final isRow in [true, false]) {
    final next = Float64List(now.length);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        var sum = 0.0;
        for (var i = -reach; i <= reach; i++) {
          final at = isRow ? y * width + (x + i).clamp(0, width - 1) : (y + i).clamp(0, height - 1) * width + x;
          sum += now[at] * kernel[i + reach];
        }
        next[y * width + x] = sum / total;
      }
    }
    now = next;
  }
  double noise() => sqrt(-2 * log(1 - random.nextDouble())) * cos(2 * pi * random.nextDouble());
  return GrayImage(
    width,
    height,
    Uint8List.fromList([for (final value in now) (value + shot.noise * noise()).round().clamp(0, 255)]),
  );
}
