import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_codes/pure_codes.dart';

/// A damage of the paper. It returns the brightness of a point on the paper from 0 to 1, or `null` for no damage.
typedef Damage = double? Function(double u, double v);

/// The height of the bars on a label from [labelOf], as a part of the width of the label.
const kBarHeight = 0.35;

/// Returns a square white label with a barcode in the middle.
Bitmap labelOf(BarcodeSymbol symbol) =>
    squareLabelOf(symbol.toBitmap(height: (kBarHeight * symbol.toBitmap(height: 1).width).round()));

/// Returns a square white label with [code] in the middle. The width of the code must not be less than its height.
Bitmap squareLabelOf(Bitmap code) {
  final side = code.width;
  return Bitmap(width: side, height: side)
    ..rectV(c: (x: 0, y: 0), size: (width: side, height: side), v: false)
    ..embed(c: (x: 0, y: (side - code.height) ~/ 2), src: code);
}

/// A photo of a code on paper: the position of the camera, and the faults of the photo.
final class Scene {
  /// Creates a scene. The angles are in degrees.
  const Scene({
    this.side = 240,
    this.turn = 0,
    this.tilt = 0,
    this.curve = 0,
    this.blur = 0,
    this.noise = 0,
    this.shadow = 0,
    this.paper = 235,
    this.damage,
  });

  /// The approximate side of the paper in the photo, in pixels.
  final double side;

  /// The turn of the paper in its plane.
  final double turn;

  /// The angle between the camera and the direct view.
  final double tilt;

  /// The part of a cylinder that the paper covers. It is 0 for flat paper.
  final double curve;

  /// The standard deviation of the blur, in pixels.
  final double blur;

  /// The standard deviation of the noise. The brightness is from 0 to 255.
  final double noise;

  /// The part of the light that the darkest side of the photo does not get, from 0 to 1.
  final double shadow;

  /// The brightness of the area around the paper.
  final int paper;

  /// The damage of the paper.
  final Damage? damage;

  /// Returns the photo of [code]. The bitmap includes its quiet zone, and it fills the paper.
  CodeImage photograph(Bitmap code, math.Random random) {
    final size = (side * 1.5).round();
    final light = Float64List(size * size);
    final camera = _Camera(this, size);
    for (var y = 0, i = 0; y < size; y++) {
      for (var x = 0; x < size; x++, i++) {
        for (var s = 0; s < 9; s++) {
          light[i] += _lightAt(camera.paperAt(x + (s % 3) / 3 + 1 / 6, y + (s ~/ 3) / 3 + 1 / 6), code) / 9;
        }
        light[i] *= 1 - shadow * x / size;
      }
    }
    final blurred = _blur(light, size);
    final data = Uint8List(size * size);
    for (var i = 0; i < data.length; i++) {
      data[i] = (blurred[i] + noise * _normal(random)).round().clamp(0, 255);
    }
    return CodeImage(width: size, height: size, data: data, format: .grayscale);
  }

  double _lightAt((double, double)? point, Bitmap code) {
    if (point == null) return paper.toDouble();
    final (u, v) = point;
    if (u < 0 || v < 0 || u >= 1 || v >= 1) return paper.toDouble();
    if (damage?.call(u, v) case final value?) return 20 + value * 215;
    return code.get(x: (u * code.width).toInt(), y: (v * code.width).toInt()) ? 20 : 235;
  }

  Float64List _blur(Float64List light, int size) {
    if (blur == 0) return light;
    final reach = (blur * 3).ceil();
    final kernel = [for (var i = -reach; i <= reach; i++) math.exp(-i * i / (2 * blur * blur))];
    final total = kernel.reduce((a, b) => a + b);
    Float64List pass(Float64List source, int step, int Function(int) lineOf) {
      final out = Float64List(source.length);
      for (var i = 0; i < out.length; i++) {
        final place = lineOf(i);
        for (var k = -reach; k <= reach; k++) {
          final offset = (place + k).clamp(0, size - 1) - place;
          out[i] += source[i + offset * step] * kernel[k + reach] / total;
        }
      }
      return out;
    }

    return pass(pass(light, 1, (i) => i % size), size, (i) => i ~/ size);
  }
}

double _normal(math.Random random) =>
    math.sqrt(-2 * math.log(1 - random.nextDouble())) * math.cos(2 * math.pi * random.nextDouble());

/// Finds the point of the paper that a pixel shows. The paper has the side 1, and the camera is at the distance 3.
final class _Camera {
  _Camera(this._scene, this._size);

  static const _distance = 3.0;

  final Scene _scene;
  final int _size;

  late final double _tilt = _scene.tilt * math.pi / 180;
  late final double _turn = _scene.turn * math.pi / 180;
  late final double _radius = _scene.curve == 0 ? 0 : 1 / (_scene.curve * math.pi / 180);

  (double, double)? paperAt(double px, double py) {
    // The direction of the ray, and its start, in the space of the camera. Then turn them into the space of the paper.
    final (dx, dy) = ((px - _size / 2) / _scene.side / _distance, (py - _size / 2) / _scene.side / _distance);
    final direction = _toPaper(dx, dy, -1);
    final start = _toPaper(0, 0, _distance);
    final hit = _radius == 0 ? _hitPlane(start, direction) : _hitCylinder(start, direction);
    return hit == null ? null : (hit.$1 + 0.5, hit.$2 + 0.5);
  }

  (double, double, double) _toPaper(double x, double y, double z) {
    final (y1, z1) = (y * math.cos(_tilt) - z * math.sin(_tilt), y * math.sin(_tilt) + z * math.cos(_tilt));
    return (x * math.cos(_turn) + y1 * math.sin(_turn), y1 * math.cos(_turn) - x * math.sin(_turn), z1);
  }

  (double, double)? _hitPlane((double, double, double) start, (double, double, double) direction) {
    final t = -start.$3 / direction.$3;
    return t <= 0 ? null : (start.$1 + t * direction.$1, start.$2 + t * direction.$2);
  }

  /// The axis of the cylinder goes along the `y` axis, and the middle of the paper is at the origin.
  (double, double)? _hitCylinder((double, double, double) start, (double, double, double) direction) {
    final (x0, z0) = (start.$1, start.$3 + _radius);
    final a = direction.$1 * direction.$1 + direction.$3 * direction.$3;
    final b = x0 * direction.$1 + z0 * direction.$3;
    final c = x0 * x0 + z0 * z0 - _radius * _radius;
    final root = b * b - a * c;
    if (root < 0) return null;
    final t = (-b - math.sqrt(root)) / a;
    return (_radius * math.atan2(x0 + t * direction.$1, z0 + t * direction.$3), start.$2 + t * direction.$2);
  }
}
