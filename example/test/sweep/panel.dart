import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:pure_qr/pure_qr.dart';
import 'package:pure_qr_example/src/frame.dart';
import 'package:pure_qr_example/src/sweep/lens.dart';
import 'package:pure_qr_example/src/sweep/space.dart';

/// The number of pixels of the panel for one unit of length.
const _resolution = 420;

/// A flat panel with QR codes on a surface with a texture. The panel is at the distance 1 from the start of the camera.
class Panel {
  /// Creates a panel with the codes [texts], [size] wide, with their centers at the positions of [centers].
  Panel({required this.texts, required this.centers, this.size = 0.22, this.width = 6, this.height = 3, int seed = 1})
    : _pixels = Uint8List((width * _resolution).round() * (height * _resolution).round()) {
    _paintTexture(math.Random(seed));
    for (final (i, text) in texts.indexed) {
      _paintCode(text, centers[i]);
    }
  }

  final List<String> texts;
  final List<Offset> centers;
  final double size;
  final double width;
  final double height;
  final Uint8List _pixels;

  int get _columns => (width * _resolution).round();
  int get _rows => (height * _resolution).round();

  void _paintTexture(math.Random random) {
    _pixels.fillRange(0, _pixels.length, 170);
    for (var i = 0; i < 260 * width * height / 4; i++) {
      final (w, h) = (6 + random.nextInt(50), 6 + random.nextInt(50));
      final (left, top) = (random.nextInt(_columns - w), random.nextInt(_rows - h));
      final value = 90 + random.nextInt(130);
      for (var y = top; y < top + h; y++) {
        _pixels.fillRange(y * _columns + left, y * _columns + left + w, value);
      }
    }
  }

  void _paintCode(String text, Offset center) {
    final code = encodeQR(text: text).valueOrNull!.toBitmap(border: 3);
    final side = (size * _resolution * code.width / (code.width - 6)).round();
    final left = ((center.dx + width / 2) * _resolution - side / 2).round();
    final top = ((center.dy + height / 2) * _resolution - side / 2).round();
    for (var y = 0; y < side; y++) {
      for (var x = 0; x < side; x++) {
        final dark = code.get(x: x * code.width ~/ side, y: y * code.width ~/ side);
        _pixels[(top + y) * _columns + left + x] = dark ? 25 : 235;
      }
    }
  }

  /// Returns the frame of a camera at [pose], in landscape as the sensor of a phone gives it.
  LumaFrame photo(Pose pose, {required Size size, required int rotation, double noise = 3, int seed = 1}) {
    final lens = Lens(frameSize: size, rotation: rotation);
    final random = math.Random(seed);
    final (w, h) = (size.width.toInt(), size.height.toInt());
    final bytes = Uint8List(w * h);
    final back = pose.turn.inverse;
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final ray = back.apply(lens.directionOf(Offset(x + 0.5, y + 0.5)));
        final distance = (1 - pose.center.z) / ray.z;
        final point = pose.center + ray * distance;
        final column = ((point.x + width / 2) * _resolution).floor();
        final row = ((point.y + height / 2) * _resolution).floor();
        final inside = distance > 0 && column >= 0 && row >= 0 && column < _columns && row < _rows;
        final value = inside ? _pixels[row * _columns + column] : 120;
        bytes[y * w + x] = (value + (random.nextDouble() * 2 - 1) * noise).round().clamp(0, 255);
      }
    }
    return (width: w, height: h, bytes: bytes, bytesPerRow: w);
  }

  /// The real corners of the code [index].
  List<Vec> cornersOf(int index) => [
    for (final (x, y) in const [(-0.5, -0.5), (0.5, -0.5), (0.5, 0.5), (-0.5, 0.5)])
      Vec(centers[index].dx + x * size, centers[index].dy + y * size, 1),
  ];
}
