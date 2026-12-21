import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_qr/pure_qr.dart';

/// A logo of 96 x 96 pixels: a violet disc with a white ring and a white square in the middle, as an app icon.
final QrLogo sampleLogo = QrLogo(image: _logoPixels(), size: 0.22);

/// A picture of a sunset: a sky from orange to violet, a yellow sun and green hills.
final QrPicture samplePicture = QrPicture(image: _sunsetPixels(320, 320));

QrImage _logoPixels() {
  const side = 96;
  final data = Uint8List(side * side * 4);
  for (var y = 0; y < side; y++) {
    for (var x = 0; x < side; x++) {
      final distance = math.sqrt(math.pow(x - 47.5, 2) + math.pow(y - 47.5, 2));
      final isSquare = (x - 47.5).abs() < 14 && (y - 47.5).abs() < 14;
      final color = switch (distance) {
        > 47 => const [0, 0, 0, 0],
        > 40 => const [255, 255, 255, 255],
        _ when isSquare => const [255, 255, 255, 255],
        _ => const [106, 27, 154, 255],
      };
      data.setAll((y * side + x) * 4, color);
    }
  }
  return QrImage(width: side, height: side, data: data, format: ImageFormat.rgba);
}

QrImage _sunsetPixels(int width, int height) {
  final data = Uint8List(width * height * 3);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final t = y / height;
      var color = [(255 - 120 * t).round(), (150 - 100 * t).round(), (60 + 120 * t).round()];
      if (math.pow(x - width * 0.6, 2) + math.pow(y - height * 0.45, 2) < math.pow(height * 0.16, 2)) {
        color = [255, 220, 90];
      }
      if (y > height * (0.68 + 0.08 * math.sin(x / width * 6))) color = [30, 90 + x % 40, 50];
      data.setAll((y * width + x) * 3, color);
    }
  }
  return QrImage(width: width, height: height, data: data, format: ImageFormat.rgb);
}

/// Small PNG files that show each module shape and each finder shape.
typedef ShapeSamples = ({Map<QrModuleShape, Uint8List> modules, Map<QrFinderShape, Uint8List> finders});

/// Returns a small code in each module shape, and in each finder shape. Call it in a background isolate.
ShapeSamples renderShapeSamples({int size = 112}) {
  final code = encodeQR(text: 'pure_qr', opts: const QrOpts(version: 1)).valueOrNull;
  if (code == null) return (modules: const {}, finders: const {});
  Uint8List png(QrStyle style) => QrPng.render(code, style: style, size: size).valueOrNull ?? Uint8List(0);
  return (
    modules: {
      for (final shape in QrModuleShape.values) shape: png(QrStyle(modules: QrModuleStyle(shape: shape), quietZone: 1)),
    },
    finders: {
      for (final shape in QrFinderShape.values)
        shape: png(
          QrStyle(
            modules: const QrModuleStyle(fill: QrFill.solid(0xFFB0B0B0)),
            finders: QrFinderStyle(ring: shape, center: shape, ringFill: const QrFill.solid(0xFF000000)),
            quietZone: 1,
          ),
        ),
    },
  );
}
