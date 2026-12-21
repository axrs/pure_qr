// The output of a benchmark goes to the terminal.
// ignore_for_file: avoid_print
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_qr/pure_qr.dart';

/// One image of the benchmark: its size, the side of the cell for each code, and the limits of the module size.
typedef _Case = ({int width, int height, int cell, double minModule, double maxModule});

const List<_Case> _cases = [
  (width: 4000, height: 3000, cell: 300, minModule: 3, maxModule: 5),
  (width: 4000, height: 3000, cell: 150, minModule: 3, maxModule: 5),
  (width: 4000, height: 3000, cell: 120, minModule: 2.5, maxModule: 4),
  (width: 4000, height: 3000, cell: 80, minModule: 1.5, maxModule: 2.4),
  (width: 8000, height: 6000, cell: 120, minModule: 2.5, maxModule: 4),
];

/// The number of times that the benchmark reads each image. The report gives the median time.
const _rounds = 3;

/// Measures `QrDecoder.decodeMulti` on images with hundreds or thousands of codes.
///
/// Each image has one code in each cell of a grid. Each code has a random angle and a random module size. The codes
/// are sharp, so the result shows the speed of the search, not the quality of the image.
void main() {
  print('image      codes  modules (px)   read  wrong  median ms');
  for (final test in _cases) {
    final (:image, :texts) = _imageOf(test);
    final times = <int>[];
    var results = <QrDecodeResult>[];
    for (var round = 0; round < _rounds; round++) {
      final watch = Stopwatch()..start();
      results = QrDecoder.decode(image).valueOrNull ?? const [];
      times.add(watch.elapsedMilliseconds);
    }
    times.sort();
    final read = {for (final result in results) result.text}.intersection(texts).length;
    print(
      '${'${test.width ~/ 1000}k×${test.height ~/ 1000}k'.padRight(9)}'
      '${texts.length.toString().padLeft(6)}  '
      '${'${test.minModule}–${test.maxModule}'.padRight(13)}'
      '${read.toString().padLeft(6)}'
      '${(results.length - read).toString().padLeft(7)}'
      '${times[_rounds ~/ 2].toString().padLeft(11)}',
    );
  }
}

/// Draws one code in each cell of the grid of [test]. Returns the image and the texts of the codes.
({QrImage image, Set<String> texts}) _imageOf(_Case test) {
  final (:width, :height, :cell, :minModule, :maxModule) = test;
  final random = math.Random(7);
  final data = Uint8List(width * height)..fillRange(0, width * height, 200);
  final texts = <String>{};
  for (var top = 0; top + cell <= height; top += cell) {
    for (var left = 0; left + cell <= width; left += cell) {
      final text = 'C${texts.length}-${random.nextInt(1 << 30)}';
      final code = _encode(text: text);
      // The diagonal of the code must fit in the cell.
      final module = math.min(
        minModule + random.nextDouble() * (maxModule - minModule),
        (cell - 4) / (code.width * math.sqrt2),
      );
      final angle = random.nextDouble() * 2 * math.pi;
      _draw(
        data,
        width: width,
        height: height,
        code: code,
        module: module,
        angle: angle,
        center: (
          x: left + cell / 2,
          y: top + cell / 2,
        ),
      );
      texts.add(text);
    }
  }
  return (image: QrImage(width: width, height: height, data: data, format: .grayscale), texts: texts);
}

/// Draws [code] into [data], with its center at [center], turned by [angle] radians.
void _draw(
  Uint8List data, {
  required int width,
  required int height,
  required Bitmap code,
  required double module,
  required double angle,
  required ({double x, double y}) center,
}) {
  final side = code.width;
  final (cos, sin) = (math.cos(angle), math.sin(angle));
  final half = side * module * math.sqrt2 / 2;
  final (top, bottom) = (math.max(0, (center.y - half).floor()), math.min(height - 1, (center.y + half).ceil()));
  final (left, right) = (math.max(0, (center.x - half).floor()), math.min(width - 1, (center.x + half).ceil()));
  for (var y = top; y <= bottom; y++) {
    for (var x = left; x <= right; x++) {
      final (dx, dy) = (x + 0.5 - center.x, y + 0.5 - center.y);
      final u = (cos * dx + sin * dy) / module + side / 2;
      final v = (-sin * dx + cos * dy) / module + side / 2;
      if (u < 0 || v < 0 || u >= side || v >= side) continue;
      data[y * width + x] = code.get(x: u.toInt(), y: v.toInt()) ? 30 : 235;
    }
  }
}

/// Returns the code of [text]. Stops the benchmark if the encoder fails.
Bitmap _encode({required String text, QrOpts? opts, int scale = 1}) => switch (encodeQR(text: text, opts: opts)) {
  QrSuccess(:final value) => value.toBitmap(scale: scale),
  final QrFailure<QrSymbol> failure => throw StateError('$failure'),
};
