import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_qr/pure_qr.dart';

/// The folder of the images of the Android app.
const _folder = 'android/app/src/main/res';

/// The sizes of the icon for Android 7 and older, in pixels. Newer versions use the vector images.
const _sizes = {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192};

/// The number of samples on each side of a pixel.
const _samples = 4;

/// Draws the icon of the app as PNG files: `dart run tool/draw_icon.dart`.
///
/// The shapes are the same as in `ic_launcher_foreground.xml`, where the side of the icon is 108 units.
void main() {
  for (final MapEntry(key: name, value: size) in _sizes.entries) {
    final png = QrPng.encode(_draw(size)).valueOrNull;
    if (png != null) File('$_folder/mipmap-$name/ic_launcher.png').writeAsBytesSync(png);
  }
}

QrImage _draw(int size) {
  final data = Uint8List(size * size * 4);
  for (var y = 0; y < size; y++) {
    for (var x = 0; x < size; x++) {
      var (r, g, b, a) = (0.0, 0.0, 0.0, 0);
      for (var i = 0; i < _samples * _samples; i++) {
        // The image shows the middle 76 units of the icon.
        final u = 16 + (x + (i % _samples + 0.5) / _samples) * 76 / size;
        final v = 16 + (y + (i ~/ _samples + 0.5) / _samples) * 76 / size;
        if (_square(u, v, center: 54, half: 35, radius: 16) > 0) continue;
        final mix = _isMark(u, v) ? null : ((u + v) / 2 - 19) / 70;
        a++;
        r += mix == null ? 255 : 0x3B + (0x1E - 0x3B) * mix;
        g += mix == null ? 255 : 0x82 + (0x40 - 0x82) * mix;
        b += mix == null ? 255 : 0xF6 + (0xAF - 0xF6) * mix;
      }
      if (a == 0) continue;
      data.setAll((y * size + x) * 4, [
        for (final channel in [r, g, b]) (channel / a).round().clamp(0, 255),
        a * 255 ~/ (_samples * _samples),
      ]);
    }
  }
  return QrImage(width: size, height: size, data: data, format: ImageFormat.rgba);
}

/// Returns `true` in the mark: a finder pattern with the tail of the letter Q.
bool _isMark(double x, double y) =>
    (_square(x, y, center: 51, half: 21, radius: 12) <= 0 && _square(x, y, center: 51, half: 13.5, radius: 5) > 0) ||
    _square(x, y, center: 51, half: 7, radius: 3) <= 0 ||
    _tail(x, y) <= 0;

/// Returns the distance to a square with round corners. The distance is negative inside.
double _square(double x, double y, {required double center, required double half, required double radius}) {
  final (dx, dy) = ((x - center).abs() - half + radius, (y - center).abs() - half + radius);
  final outside = math.sqrt(math.pow(math.max(dx, 0), 2) + math.pow(math.max(dy, 0), 2));
  return outside + math.min(math.max(dx, dy), 0) - radius;
}

/// Returns the distance to the line from (66, 66) to (77, 77), which has a width of 8.
double _tail(double x, double y) {
  final along = ((x + y) / 2).clamp(66, 77);
  return math.sqrt(math.pow(x - along, 2) + math.pow(y - along, 2)) - 4;
}
