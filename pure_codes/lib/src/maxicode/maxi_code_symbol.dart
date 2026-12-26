import 'dart:math' as math;

import 'package:pure_codes/src/core/bitmap.dart';
import 'package:pure_codes/src/core/bitmap_image.dart';
import 'package:pure_codes/src/core/image.dart';
import 'package:pure_codes/src/maxicode/maxi_code_geometry.dart';
import 'package:pure_codes/src/maxicode/maxi_code_layout.dart';

/// The width of the light area around a code in modules, if the caller does not give a width.
const _defaultBorder = 1;

/// The default number of pixels for each module. A hexagon needs more pixels than a square.
const _defaultScale = 8;

/// The size of a hexagon in comparison with its space. The light lines between the hexagons keep the rows apart.
const _fill = 0.92;

/// An encoded MaxiCode. Its modules are hexagons, with three rings in the middle.
final class MaxiCodeSymbol {
  /// Creates a symbol from the [_modules], row by row, with 30 values for each of the 33 rows.
  const MaxiCodeSymbol(this._modules);

  final List<bool> _modules;

  /// Returns `true` if a module is dark. The rows with an odd number have 29 modules, and the others have 30.
  bool isDark({required int row, required int column}) =>
      row >= 0 && row < kMaxiRows && column >= 0 && column < kMaxiColumns && _modules[row * kMaxiColumns + column];

  /// Returns the code as a new [Bitmap], with [scale] pixels for each module and a light [border] in modules.
  ///
  /// With less than 6 pixels for each module, the hexagons are not clear.
  Bitmap toBitmap({int border = _defaultBorder, int scale = _defaultScale}) {
    final (side, factor) = (math.max(0, border), math.max(1, scale));
    final width = (kMaxiWidth.toInt() + 2 * side) * factor;
    final height = ((kMaxiHeight + 2 * side) * factor).ceil();
    return Bitmap(width: width, height: height)..rectFn(
      c: (x: 0, y: 0),
      size: (width: width, height: height),
      fn: (p, _) => _isDarkAt((p.x + 0.5) / factor - side, (p.y + 0.5) / factor - side),
    );
  }

  /// Returns `true` if a hexagon or a ring is at the position ([x], [y]).
  bool _isDarkAt(double x, double y) {
    final (fromMiddle, fromRow) = (x - kMaxiMiddleColumn, y - kMaxiTop - kMaxiMiddleRow * kMaxiRowPitch);
    final radius = math.sqrt(fromMiddle * fromMiddle + fromRow * fromRow);
    if (radius < kMaxiRings.last) return kMaxiRings.where((edge) => edge <= radius).length.isOdd;
    final above = ((y - kMaxiTop) / kMaxiRowPitch).floor();
    return [above, above + 1].any((row) {
      final column = (x - (row.isOdd ? 0.5 : 0)).floor();
      if (!isDark(row: row, column: column)) return false;
      final dx = (x - maxiColumnOf(row, column)).abs();
      final dy = (y - kMaxiTop - row * kMaxiRowPitch).abs();
      return math.max(dx, dx / 2 + dy * kMaxiRowPitch) <= _fill / 2;
    });
  }

  /// Returns the code as a grayscale image. The arguments are those of [toBitmap].
  CodeImage toImage({int border = _defaultBorder, int scale = _defaultScale}) =>
      imageOfBitmap(toBitmap(border: border, scale: scale));

  /// Returns the code as SVG text, with a light [border]. One unit of the drawing is one module.
  String toSvg({int border = _defaultBorder}) {
    final side = math.max(0, border);
    final (width, height) = (_number(kMaxiWidth + 2 * side), _number(kMaxiHeight + 2 * side));
    return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 $width $height">'
        '<path fill="#fff" d="M0 0h${width}v${height}H0z"/><path d="${_hexagonsOf(side)}"/>${_ringsOf(side)}</svg>';
  }

  /// Returns the path of the dark modules.
  String _hexagonsOf(int side) {
    final half = _number(_fill / 2);
    final (long, short) = (_number(_fill * kMaxiTop / 2), _number(_fill * kMaxiTop));
    final hexagon = 'l$half $long v$short l-$half $long l-$half -$long v-$short z';
    return [
      for (var row = 0; row < kMaxiRows; row++)
        for (var column = 0; column < kMaxiColumns; column++)
          if (isDark(row: row, column: column))
            'M${_number(side + maxiColumnOf(row, column))} '
                '${_number(side + kMaxiTop + row * kMaxiRowPitch - _fill * kMaxiTop)}$hexagon',
    ].join();
  }
}

/// Returns the three rings as SVG circles.
String _ringsOf(int side) {
  final (x, y) = (_number(side + kMaxiMiddleColumn), _number(side + kMaxiTop + kMaxiMiddleRow * kMaxiRowPitch));
  return [
    for (var i = 0; i < kMaxiRings.length; i += 2)
      '<circle cx="$x" cy="$y" r="${_number((kMaxiRings[i] + kMaxiRings[i + 1]) / 2)}" fill="none" stroke="#000" '
          'stroke-width="${_number(kMaxiRings[i + 1] - kMaxiRings[i])}"/>',
  ].join();
}

/// Returns [value] with 3 decimals or less. The text is the same on each platform, also for a whole number.
String _number(double value) => '${(value * 1000).round() / 1000}'.replaceFirst(RegExp(r'\.0$'), '');
