import 'dart:math' as math;

import 'package:pure_qr/pure_qr.dart';
import 'package:pure_qr/src/finder_scanner.dart';
import 'package:test/test.dart';

import 'test_utils.dart';

const _text = 'https://example.com/styled';
const _pixelsPerModule = 6;
const _quietZone = 4;

/// Returns `true` if a style of finder pattern is dark at the offset ([dx], [dy]) from its center, in modules.
typedef _FinderStyle = bool Function(double dx, double dy);

/// A thin circle with gaps and four dots on it, around a round center. The diagonal lines cross only the thin circle.
bool _planet(double dx, double dy) {
  final distance = math.sqrt(dx * dx + dy * dy);
  if (distance <= 1.5) return true;
  final onCircle = (distance - 3).abs() <= 0.075 && (math.atan2(dy, dx) * 3 / 0.5).floor().isEven;
  bool isDot(double x, double y) => (dx - x) * (dx - x) + (dy - y) * (dy - y) <= 0.25;
  return onCircle || isDot(3, 0) || isDot(-3, 0) || isDot(0, 3) || isDot(0, -3);
}

/// A square center and four bars, with open corners. The diagonal lines do not cross the bars.
bool _bars(double dx, double dy) {
  final (x, y) = (dx.abs(), dy.abs());
  if (x <= 1.45 && y <= 1.45) return true;
  return (y >= 2.55 && y <= 3.45 && x <= 2.5) || (x >= 2.55 && x <= 3.45 && y <= 2.5);
}

/// The style [_bars], with a dark line on each diagonal from the center to the corners.
bool _barsWithCross(double dx, double dy) => _bars(dx, dy) || ((dx.abs() - dy.abs()).abs() <= 0.3 && dx.abs() <= 3.5);

/// Returns the code of [_text], with each finder pattern in [style].
Bitmap _styledCode(_FinderStyle style) {
  final code = encodeCode(text: _text, opts: const QrOpts(border: 0));
  final size = code.width;
  final side = (size + 2 * _quietZone) * _pixelsPerModule;
  final bitmap = Bitmap(width: side, height: side);
  final centers = [(3.5, 3.5), (size - 3.5, 3.5), (3.5, size - 3.5)];
  for (var py = 0; py < side; py++) {
    for (var px = 0; px < side; px++) {
      final x = (px + 0.5) / _pixelsPerModule - _quietZone;
      final y = (py + 0.5) / _pixelsPerModule - _quietZone;
      final finder = centers.where((c) => (x - c.$1).abs() < 4 && (y - c.$2).abs() < 4).firstOrNull;
      final isDark = switch (finder) {
        (final cx, final cy) => style(x - cx, y - cy),
        null => x >= 0 && y >= 0 && x < size && y < size && code.get(x: x.floor(), y: y.floor()),
      };
      bitmap.set(x: px, y: py, v: isDark);
    }
  }
  return bitmap;
}

List<String> _textsOf(Bitmap bitmap) => successOf(QrDecoder.decode(imageOfBitmap(bitmap))).map((r) => r.text).toList();

void main() {
  test('a code with finder patterns in the style "planet" decodes', () {
    expect(_textsOf(_styledCode(_planet)), [_text]);
  });

  test('a code with finder patterns of four bars decodes', () {
    expect(_textsOf(_styledCode(_bars)), [_text]);
  });

  test('the three finder patterns of four bars are candidates', () {
    final found = collectFinderCandidates(_styledCode(_bars), exhaustive: true);

    expect(found.where((p) => p.count >= 2), hasLength(3));
  });

  test('a dark line from the center to the corners is not the light area of a styled finder pattern', () {
    final found = collectFinderCandidates(_styledCode(_barsWithCross), exhaustive: true);

    expect(found, isEmpty);
  });
}
