import 'package:pure_qr/pure_qr.dart';
import 'package:test/test.dart';

import 'test_utils.dart';

const _main = QrFill.solid(0xFF100000);
const _accent = QrFill.solid(0xFF200000);
const _detail = QrFill.solid(0xFFF0F000);

final _symbol = successOf(encodeQR(text: 'https://example.com'));

/// Returns the bounds of each outline of the layers with [fill], in modules from the top left corner of the code.
List<({double left, double top, double width, double height})> _boundsOf(QrStyle style, QrFill fill) {
  final bounds = <({double left, double top, double width, double height})>[];
  for (final layer in successOf(style.draw(_symbol)).layers.where((l) => identical(l.fill, fill))) {
    var points = <(double, double)>[];
    layer.path.visit(
      moveTo: (x, y) => points = [(x, y)],
      lineTo: (x, y) => points.add((x, y)),
      cubicTo: (_, _, _, _, x, y) => points.add((x, y)),
      close: () {
        final (xs, ys) = ([for (final p in points) p.$1]..sort(), [for (final p in points) p.$2]..sort());
        bounds.add((left: xs.first, top: ys.first, width: xs.last - xs.first, height: ys.last - ys.first));
      },
    );
  }
  return bounds;
}

/// Returns the lengths of the horizontal lines of dark modules out of the finder patterns.
List<int> _lines() {
  final lines = <int>[];
  for (var y = 0; y < _symbol.size; y++) {
    var length = 0;
    for (var x = 0; x <= _symbol.size; x++) {
      if (x < _symbol.size && _symbol.isDark(x: x, y: y) && _symbol.roleAt(x: x, y: y) != .finder) {
        length++;
      } else {
        if (length > 0) lines.add(length);
        length = 0;
      }
    }
  }
  return lines;
}

void main() {
  test('morse draws a dah for each 3 modules of a line and a dit for each other module', () {
    const style = QrStyle(
      modules: QrModuleStyle(shape: .morse, fill: _main, accentFill: _accent),
      finders: QrFinderStyle(ringFill: .solid(0xFF000000)),
      quietZone: 0,
    );
    final (dahs, dits) = (_boundsOf(style, _main), _boundsOf(style, _accent));

    expect(dahs, hasLength(_lines().fold<int>(0, (sum, length) => sum + length ~/ 3)));
    expect(dits, hasLength(_lines().fold<int>(0, (sum, length) => sum + length % 3)));
    expect(dahs.map((b) => b.width), everyElement(closeTo(3, 1e-9)));
    expect(dits.map((b) => b.width), everyElement(closeTo(1, 1e-9)));
  });

  test('a ribbon or a cap of the gifts does not cover the center of a module', () {
    const style = QrStyle(
      modules: QrModuleStyle(shape: .gifts, fill: _main, accentFill: _accent, detailFill: _detail),
      finders: QrFinderStyle(ringFill: .solid(0xFF000000)),
      quietZone: 0,
    );
    final details = _boundsOf(style, _detail);

    expect(details, isNotEmpty);
    expect(_boundsOf(style, _main), isNotEmpty);
    expect(_boundsOf(style, _accent), isNotEmpty);
    for (final (:left, :top, :width, :height) in details) {
      final column = (left + width / 2).floor() + 0.5;
      final row = (top + height / 2).floor() + 0.5;
      // A long ribbon crosses two modules. The center of each one must be out of it.
      final inColumn = left < column && left + width > column;
      final inRow = (row > top && row < top + height) || height > 1;
      expect(inColumn && inRow && width < 1, isFalse, reason: '$left $top $width $height');
    }
  });

  test('with no accent fill and no detail fill, a shape has one color and no ribbons', () {
    const style = QrStyle(
      modules: QrModuleStyle(shape: .gifts, fill: _main),
      finders: QrFinderStyle(ring: .wreath, center: .telegraph),
    );

    expect(successOf(style.draw(_symbol)).layers.map((l) => l.fill), everyElement(same(_main)));
  });

  test('a finder pattern with two colors uses the accent fills', () {
    const style = QrStyle(
      finders: QrFinderStyle(ring: .telegraph, center: .wreath, ringAccentFill: _accent, centerAccentFill: _detail),
    );

    // 8 dits next to the corners and 4 dits at the corners, for each of the 3 finder patterns.
    expect(_boundsOf(style, _accent), hasLength(3 * 12));
    // The two parts of a ribbon, the two loops of a bow, and its knot.
    expect(_boundsOf(style, _detail), hasLength(3 * 5));
  });

  test('a picture replaces the colors of the gifts, and removes the ribbons', () {
    final pixels = successOf(QrRaster.render(_symbol, style: QrStylePresets.ocean, size: 64));
    final style = QrStyle(
      modules: const QrModuleStyle(shape: .gifts, fill: _main, accentFill: _accent, detailFill: _detail),
      finders: const QrFinderStyle(ringFill: .solid(0xFF000000)),
      picture: QrPicture(image: pixels),
    );
    final fills = successOf(style.draw(_symbol)).layers.map((l) => l.fill);

    expect(fills, isNot(anyOf(contains(_main), contains(_accent), contains(_detail))));
  });
}
