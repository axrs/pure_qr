import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_qr/src/drawing.dart';
import 'package:pure_qr/src/image.dart';
import 'package:pure_qr/src/result.dart';
import 'package:pure_qr/src/style.dart';
import 'package:pure_qr/src/symbol.dart';

/// The largest side of an image of [QrRaster], in pixels.
const kMaxRasterSize = 4096;

/// Draws a styled code as pixels, with smooth edges.
abstract final class QrRaster {
  /// Returns the pixels of [symbol] in [style], as an RGBA [QrImage] of [size] x [size] pixels.
  ///
  /// The result is a [QrFailure] with [QrFailureReason.invalidOptions] if a value of the style is not permitted, or if
  /// [size] is not 1 to [kMaxRasterSize].
  static QrResult<QrImage> render(QrSymbol symbol, {QrStyle style = const QrStyle(), int size = 512}) {
    if (size < 1 || size > kMaxRasterSize) {
      return QrFailure(.invalidOptions, 'size is $size, but it must be 1 to $kMaxRasterSize');
    }
    return style.draw(symbol).map((drawing) => of(drawing, size: size));
  }

  /// Returns the pixels of [drawing], as an RGBA [QrImage] of [size] x [size] pixels.
  ///
  /// A [size] out of 1 to [kMaxRasterSize] becomes the nearest permitted size. A pixel with no paint is transparent.
  static QrImage of(QrDrawing drawing, {int size = 512}) {
    final side = size.clamp(1, kMaxRasterSize);
    final scale = side / drawing.size;
    final pixels = Uint8List(side * side * 4);
    final coverage = _Coverage(side);
    if (drawing.background case final fill?) {
      _paint(pixels, coverage..fillAll(), fill, side: side);
    }
    for (final layer in drawing.layers) {
      coverage
        ..clear()
        ..addPath(layer.path, scale: scale);
      _paint(pixels, coverage, layer.fill, side: side);
    }
    if (drawing.logo case final layer?) _drawLogoOf(pixels, layer, scale: scale, side: side);
    return QrImage(width: side, height: side, data: pixels, format: .rgba);
  }
}

/// The part of each pixel that an area covers, from 0 to 1.
///
/// Each line of the outline adds the signed area to its right to a buffer. The sum of the buffer from the first pixel
/// then gives the coverage. This is the method of the font renderer `font-rs`.
final class _Coverage {
  _Coverage(this.side) : _area = Float32List(side * side + 2);

  final int side;
  final Float32List _area;

  /// The coverage of each pixel, after [_finish].
  late final Float32List values = Float32List(side * side);

  void clear() => _area.fillRange(0, _area.length, 0);

  void fillAll() => values.fillRange(0, values.length, 1);

  void addPath(QrPath path, {required double scale}) {
    var (startX, startY, lastX, lastY) = (0.0, 0.0, 0.0, 0.0);
    path.visit(
      moveTo: (x, y) => (startX, startY, lastX, lastY) = (x * scale, y * scale, x * scale, y * scale),
      lineTo: (x, y) {
        _line(lastX, lastY, toX: x * scale, toY: y * scale);
        (lastX, lastY) = (x * scale, y * scale);
      },
      cubicTo: (x1, y1, x2, y2, x, y) {
        _cubic([lastX, lastY, x1 * scale, y1 * scale, x2 * scale, y2 * scale, x * scale, y * scale]);
        (lastX, lastY) = (x * scale, y * scale);
      },
      close: () {
        _line(lastX, lastY, toX: startX, toY: startY);
        (lastX, lastY) = (startX, startY);
      },
    );
    _finish();
  }

  /// Adds a cubic curve as short lines. The control points are in [p], as x0, y0, x1, y1, x2, y2, x3, y3.
  void _cubic(List<double> p) {
    final length = (p[2] - p[0]).abs() + (p[3] - p[1]).abs() + (p[4] - p[2]).abs();
    final steps = (length + (p[5] - p[3]).abs() + (p[6] - p[4]).abs() + (p[7] - p[5]).abs()).clamp(2, 64).ceil();
    var (x0, y0) = (p[0], p[1]);
    for (var i = 1; i <= steps; i++) {
      final t = i / steps;
      final u = 1 - t;
      final (a, b, c, d) = (u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t);
      final x = a * p[0] + b * p[2] + c * p[4] + d * p[6];
      final y = a * p[1] + b * p[3] + c * p[5] + d * p[7];
      _line(x0, y0, toX: x, toY: y);
      (x0, y0) = (x, y);
    }
  }

  void _line(double ax, double ay, {required double toX, required double toY}) {
    final (bx, by) = (toX, toY);
    if (ay == by) return;
    final direction = ay < by ? 1.0 : -1.0;
    final (x0, y0, x1, y1) = ay < by ? (ax, ay, bx, by) : (bx, by, ax, ay);
    final slope = (x1 - x0) / (y1 - y0);
    final limit = side - 1e-4;
    final top = math.max(y0, 0.0);
    var x = x0 + (top - y0) * slope;
    for (var row = top.floor(); row < math.min(y1.ceil(), side); row++) {
      final dy = math.min(row + 1.0, y1) - math.max(row.toDouble(), y0);
      final next = x + slope * dy;
      _addSpan(row * side, from: x.clamp(0, limit), to: next.clamp(0, limit), d: dy * direction);
      x = next;
    }
  }

  /// Adds the area of a line that crosses one row from [from] to [to], with the signed height [d].
  void _addSpan(int start, {required double from, required double to, required double d}) {
    final (left, right) = from < to ? (from, to) : (to, from);
    final first = left.floor();
    final last = right.ceil();
    if (last <= first + 1) {
      final middle = (from + to) / 2 - first;
      _area[start + first] += d - d * middle;
      _area[start + first + 1] += d * middle;
    } else {
      _addWideSpan(start + first, left: left, right: right, d: d);
    }
  }

  /// Adds the area of a line that crosses more than two pixels of a row, from [left] to [right]. The first pixel is at
  /// [index].
  void _addWideSpan(int index, {required double left, required double right, required double d}) {
    final (first, last) = (left.floor(), right.ceil());
    final start = index - first;
    final inverse = 1 / (right - left);
    final leftPart = left - first;
    final rightPart = right - last + 1;
    final firstArea = 0.5 * inverse * (1 - leftPart) * (1 - leftPart);
    final lastArea = 0.5 * inverse * rightPart * rightPart;
    _area[start + first] += d * firstArea;
    var covered = firstArea;
    for (var column = first + 1; column < last - 1; column++) {
      final area = column == first + 1 ? inverse * (1.5 - leftPart) - firstArea : inverse;
      _area[start + column] += d * area;
      covered += area;
    }
    _area[start + last - 1] += d * (1 - covered - lastArea);
    _area[start + last] += d * lastArea;
  }

  void _finish() {
    var sum = 0.0;
    for (var i = 0; i < values.length; i++) {
      sum += _area[i];
      values[i] = math.min(1, sum.abs());
    }
  }
}

/// The area of a logo in the pixels: its left edge, its top edge, and the pixels for each pixel of the logo.
typedef _LogoBox = ({double left, double top, double scale});

/// Returns the area of [image] in the square of [layer], with the proportions of the image.
_LogoBox _boxOf(QrLogoLayer layer, QrImage image, {required double scale}) {
  final fit = math.min(layer.side / image.width, layer.side / image.height) * scale;
  return (
    left: layer.x * scale + (layer.side * scale - image.width * fit) / 2,
    top: layer.y * scale + (layer.side * scale - image.height * fit) / 2,
    scale: fit,
  );
}

/// Paints the pixels of the logo of [layer] over [pixels], if the logo has pixels.
void _drawLogoOf(Uint8List pixels, QrLogoLayer layer, {required double scale, required int side}) {
  if (layer.logo.image case final image?) {
    _drawLogo(
      pixels,
      image,
      box: _boxOf(layer, image, scale: scale),
      side: side,
    );
  }
}

/// Paints [image] over [pixels] in [box]. Each pixel gets the mean color of the pixels of the image that it covers.
void _drawLogo(Uint8List pixels, QrImage image, {required _LogoBox box, required int side}) {
  final (:left, :top, :scale) = box;
  final (right, bottom) = (left + image.width * scale, top + image.height * scale);
  for (var y = math.max(0, top.floor()); y < math.min(side, bottom.ceil()); y++) {
    for (var x = math.max(0, left.floor()); x < math.min(side, right.ceil()); x++) {
      final cover = _overlap(x, left, right) * _overlap(y, top, bottom);
      final from = (x: ((x - left) / scale).floor(), y: ((y - top) / scale).floor());
      final to = (x: ((x + 1 - left) / scale).ceil(), y: ((y + 1 - top) / scale).ceil());
      _blend(
        pixels,
        (y * side + x) * 4,
        color: _meanColor(image, from: from, to: to),
        cover: cover,
      );
    }
  }
}

/// Returns the part of the pixel at [index] that is between [start] and [end], from 0 to 1.
double _overlap(int index, double start, double end) =>
    (math.min(index + 1.0, end) - math.max(index.toDouble(), start)).clamp(0, 1);

/// Returns the mean color of the pixels of [image] from [from] to [to], without [to]. The color has no
/// premultiplied alpha.
QrColor _meanColor(QrImage image, {required ({int x, int y}) from, required ({int x, int y}) to}) {
  final sums = [0.0, 0.0, 0.0, 0.0];
  var count = 0;
  for (var y = math.max(0, from.y); y < math.min(image.height, math.max(to.y, from.y + 1)); y++) {
    for (var x = math.max(0, from.x); x < math.min(image.width, math.max(to.x, from.x + 1)); x++) {
      final color = _pixelOf(image, x, y);
      final alpha = (color >> 24) & 0xFF;
      for (var channel = 0; channel < 3; channel++) {
        sums[channel] += ((color >> (16 - 8 * channel)) & 0xFF) * alpha;
      }
      sums[3] += alpha;
      count++;
    }
  }
  if (count == 0 || sums[3] == 0) return 0;
  final (r, g, b) = (sums[0] ~/ sums[3], sums[1] ~/ sums[3], sums[2] ~/ sums[3]);
  return ((sums[3] / count).round() << 24) | (r << 16) | (g << 8) | b;
}

/// Returns the color of the pixel at ([x], [y]) of [image], as 0xAARRGGBB.
QrColor _pixelOf(QrImage image, int x, int y) {
  final i = y * image.bytesPerRow + x * image.pixelStride;
  final d = image.data;
  return switch (image.format) {
    .grayscale => 0xFF000000 | d[i] << 16 | d[i] << 8 | d[i],
    .rgb => 0xFF000000 | d[i] << 16 | d[i + 1] << 8 | d[i + 2],
    .rgba => d[i + 3] << 24 | d[i] << 16 | d[i + 1] << 8 | d[i + 2],
  };
}

/// Paints [fill] over [pixels], in the parts that [coverage] gives.
void _paint(Uint8List pixels, _Coverage coverage, QrFill fill, {required int side}) {
  final colorAt = _colorFunctionOf(fill, side);
  final values = coverage.values;
  for (var i = 0; i < values.length; i++) {
    final cover = values[i];
    if (cover <= 0) continue;
    _blend(pixels, i * 4, color: colorAt(i % side + 0.5, i ~/ side + 0.5), cover: cover);
  }
}

/// Puts [color] over the pixel at [index], with the opacity of the color times [cover].
void _blend(Uint8List pixels, int index, {required QrColor color, required double cover}) {
  final source = ((color >> 24) & 0xFF) / 255 * cover;
  if (source <= 0) return;
  final target = pixels[index + 3] / 255;
  final alpha = source + target * (1 - source);
  for (var channel = 0; channel < 3; channel++) {
    final value = (color >> (16 - 8 * channel)) & 0xFF;
    pixels[index + channel] = ((value * source + pixels[index + channel] * target * (1 - source)) / alpha).round();
  }
  pixels[index + 3] = (alpha * 255).round();
}

/// Returns a function that gives the color of [fill] at a pixel position.
QrColor Function(double x, double y) _colorFunctionOf(QrFill fill, int side) => switch (fill) {
  QrSolidFill(:final color) => (_, _) => color,
  final QrLinearGradient linear => _linear(linear, side),
  QrRadialGradient(:final center, :final radius, :final stops) => (x, y) {
    final distance = math.sqrt(math.pow(x / side - center.x, 2) + math.pow(y / side - center.y, 2));
    return _colorAt(stops, radius <= 0 ? 1 : distance / radius);
  },
};

QrColor Function(double x, double y) _linear(QrLinearGradient gradient, int side) {
  final QrLinearGradient(:from, :to, :stops) = gradient;
  final (dx, dy) = (to.x - from.x, to.y - from.y);
  final length = dx * dx + dy * dy;
  return (x, y) => _colorAt(stops, length == 0 ? 0 : ((x / side - from.x) * dx + (y / side - from.y) * dy) / length);
}

/// Returns the color of the gradient [stops] at [t]. Before the first stop and after the last stop, the color is the
/// same as at the stop.
QrColor _colorAt(List<QrColorStop> stops, double t) {
  if (stops.isEmpty) return 0;
  if (t <= stops.first.offset) return stops.first.color;
  for (var i = 1; i < stops.length; i++) {
    final (before, after) = (stops[i - 1], stops[i]);
    if (t > after.offset) continue;
    final span = after.offset - before.offset;
    return _mix(before.color, after.color, span <= 0 ? 1 : (t - before.offset) / span);
  }
  return stops.last.color;
}

QrColor _mix(QrColor a, QrColor b, double t) {
  var result = 0;
  for (var shift = 0; shift < 32; shift += 8) {
    final (x, y) = ((a >> shift) & 0xFF, (b >> shift) & 0xFF);
    result |= (x + (y - x) * t).round() << shift;
  }
  return result;
}
