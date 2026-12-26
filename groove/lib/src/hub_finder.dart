import 'dart:math';
import 'dart:typed_data';

import 'gray_image.dart';

/// A dark dot on a light label: the possible center of a disc.
typedef Hub = ({double x, double y, double radius});

/// Finds the dots that can be the center of a disc in the [photo], the largest dot first.
List<Hub> findHubs(GrayImage photo) {
  final scale = min(1.0, 900 / max(photo.width, photo.height));
  final side = max(photo.width, photo.height).toDouble();
  final small = photo.crop(side / 2, side / 2, side, scale);
  final hubs = _dotsOf(small, _darkPixels(small)).where((hub) => _hasLabel(small, hub)).toList()
    ..sort((a, b) => b.radius.compareTo(a.radius));
  return [for (final hub in hubs.take(8)) (x: hub.x / scale, y: hub.y / scale, radius: hub.radius / scale)];
}

/// Marks each pixel that is darker than the area around it.
Uint8List _darkPixels(GrayImage image) {
  final size = image.width;
  final sums = Float64List((size + 1) * (size + 1));
  for (var y = 0; y < size; y++) {
    var row = 0.0;
    for (var x = 0; x < size; x++) {
      row += image.pixels[y * size + x];
      sums[(y + 1) * (size + 1) + x + 1] = sums[y * (size + 1) + x + 1] + row;
    }
  }
  final dark = Uint8List(size * size);
  final reach = size ~/ 10;
  for (var y = 0; y < size; y++) {
    final top = max(0, y - reach) * (size + 1);
    final bottom = min(size, y + reach + 1) * (size + 1);
    final rows = (bottom - top) ~/ (size + 1);
    for (var x = 0; x < size; x++) {
      final left = max(0, x - reach);
      final right = min(size, x + reach + 1);
      final mean = (sums[bottom + right] - sums[top + right] - sums[bottom + left] + sums[top + left]) / rows;
      if (image.pixels[y * size + x] < 0.75 * mean / (right - left)) dark[y * size + x] = 1;
    }
  }
  return dark;
}

/// Gives the groups of dark pixels with the shape of an ellipse.
Iterable<Hub> _dotsOf(GrayImage image, Uint8List dark) sync* {
  final size = image.width;
  final stack = <int>[];
  for (var start = 0; start < dark.length; start++) {
    if (dark[start] != 1) continue;
    dark[start] = 2;
    stack.add(start);
    final hub = _measure(size, dark, stack);
    if (hub != null) yield hub;
  }
}

/// Follows one group of dark pixels. Returns `null` if the group is not a full ellipse.
Hub? _measure(int size, Uint8List dark, List<int> stack) {
  var count = 0, sumX = 0, sumY = 0;
  var left = size, right = 0, top = size, bottom = 0;
  void visit(int x, int y) {
    if (x < 0 || y < 0 || x >= size || y >= size || dark[y * size + x] != 1) return;
    dark[y * size + x] = 2;
    stack.add(y * size + x);
  }

  while (stack.isNotEmpty) {
    final at = stack.removeLast();
    final x = at % size;
    final y = at ~/ size;
    count++;
    sumX += x;
    sumY += y;
    left = min(left, x);
    right = max(right, x);
    top = min(top, y);
    bottom = max(bottom, y);
    visit(x - 1, y);
    visit(x + 1, y);
    visit(x, y - 1);
    visit(x, y + 1);
  }
  final width = right - left + 1;
  final height = bottom - top + 1;
  final longest = max(width, height);
  final isDot = longest >= 7 && longest < size * 0.2 && longest < 2.4 * min(width, height);
  // An ellipse that leans fills less of its box.
  if (!isDot || count < 0.5 * width * height || count > 0.92 * width * height) return null;
  return (x: sumX / count + 0.5, y: sumY / count + 0.5, radius: longest / 2);
}

/// Whether the area around the dot is lighter than the dot, on each side.
bool _hasLabel(GrayImage image, Hub hub) {
  final center = image.at(hub.x, hub.y);
  var light = 0;
  for (var i = 0; i < 16; i++) {
    final x = hub.x + 1.7 * hub.radius * cos(i * pi / 8);
    final y = hub.y + 1.7 * hub.radius * sin(i * pi / 8);
    if (image.at(x, y) > center + 40) light++;
  }
  return light >= 13;
}
