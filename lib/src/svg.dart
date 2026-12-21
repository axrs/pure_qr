import 'dart:convert';

import 'dart:typed_data';

import 'package:pure_qr/src/drawing.dart';
import 'package:pure_qr/src/image.dart';
import 'package:pure_qr/src/png.dart';
import 'package:pure_qr/src/result.dart';
import 'package:pure_qr/src/style.dart';
import 'package:pure_qr/src/symbol.dart';

/// Writes a styled code as SVG text.
abstract final class QrSvg {
  /// Returns the SVG text of [symbol] in [style], with a width and a height of [size] pixels.
  ///
  /// The result is a [QrFailure] with [QrFailureReason.invalidOptions] if a value of the style is not permitted.
  static QrResult<String> render(QrSymbol symbol, {QrStyle style = const QrStyle(), double size = 512}) =>
      style.draw(symbol).map((drawing) => of(drawing, size: size));

  /// Returns the SVG text of [drawing], with a width and a height of [size] pixels.
  ///
  /// If [size] is not positive, the SVG has no width and no height, and fills the area that it gets.
  static String of(QrDrawing drawing, {double size = 512}) {
    final side = _number(drawing.size);
    final dimensions = size > 0 ? ' width="${_number(size)}" height="${_number(size)}"' : '';
    final defs = <String>[];
    final body = StringBuffer();
    String paint(QrFill fill) => _paintOf(fill, drawing.size, defs);
    if (drawing.background case final background?) {
      body.write('<rect width="$side" height="$side" ${paint(background)}/>');
    }
    for (final layer in drawing.layers) {
      body.write('<path ${paint(layer.fill)} d="${_pathData(layer.path)}"/>');
    }
    if (drawing.logo case final logo?) body.write(_logoElementOf(logo));
    final definitions = defs.isEmpty ? '' : '<defs>${defs.join()}</defs>';
    return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 $side $side"$dimensions>$definitions$body</svg>';
  }
}

/// Returns the `image` element of [layer], or an empty text if the logo has no `href` and no pixels.
String _logoElementOf(QrLogoLayer layer) {
  final QrLogoLayer(:logo, :x, :y, :side) = layer;
  final png = logo.image == null ? null : QrPng.encode(logo.image!).valueOrNull;
  final href = logo.href ?? (png == null ? null : 'data:image/png;base64,${base64Encode(png)}');
  if (href == null) return '';
  final escaped = href.replaceAll('&', '&amp;').replaceAll('"', '&quot;').replaceAll('<', '&lt;');
  return '<image href="$escaped" x="${_number(x)}" y="${_number(y)}" width="${_number(side)}" '
      'height="${_number(side)}" preserveAspectRatio="xMidYMid meet"/>';
}

/// Returns the attributes of [fill]. A gradient also goes into [defs], if it is not there.
///
/// The identifier of a gradient comes from its content. Thus two SVG texts in one page can use the same identifier
/// only for the same gradient.
String _paintOf(QrFill fill, double side, List<String> defs) {
  if (fill case QrSolidFill(:final color)) return 'fill="${_hex(color)}"${_opacity('fill-opacity', color)}';
  final template = _gradientOf(fill, side, id: _idMark);
  final id = 'qr${_hashOf(template).toRadixString(16)}';
  final gradient = template.replaceFirst('id="$_idMark"', 'id="$id"');
  if (!defs.contains(gradient)) defs.add(gradient);
  return 'fill="url(#$id)"';
}

/// The text that holds the place of the identifier of a gradient until the identifier is known.
const _idMark = '#';

/// Returns a hash of [text], from 0 to 2 to the power of 28. The values stay small, so the result is the same on web.
int _hashOf(String text) {
  var hash = 17;
  for (final unit in text.codeUnits) {
    hash = (hash * 31 + unit) & 0xFFFFFFF;
  }
  return hash;
}

/// Returns the SVG element of the gradient or the grid of colors [fill], with the identifier [id].
String _gradientOf(QrFill fill, double side, {required String id}) {
  if (fill is QrCellColors) return _patternOf(fill, side, id: id);
  String at(double value) => _number(value * side);
  final (tag, geometry, stops) = switch (fill) {
    QrLinearGradient(:final from, :final to, :final stops) => (
      'linearGradient',
      'x1="${at(from.x)}" y1="${at(from.y)}" x2="${at(to.x)}" y2="${at(to.y)}"',
      stops,
    ),
    QrRadialGradient(:final center, :final radius, :final stops) => (
      'radialGradient',
      'cx="${at(center.x)}" cy="${at(center.y)}" r="${at(radius)}"',
      stops,
    ),
    QrSolidFill() || QrCellColors() => ('', '', const <QrColorStop>[]),
  };
  final colors = [
    for (final (:offset, :color) in stops)
      '<stop offset="${_number(offset)}" stop-color="${_hex(color)}"${_opacity('stop-opacity', color)}/>',
  ];
  return '<$tag id="$id" gradientUnits="userSpaceOnUse" $geometry>${colors.join()}</$tag>';
}

/// Returns a `pattern` element for [cells]: a PNG image with one pixel for each cell, without smooth edges.
String _patternOf(QrCellColors cells, double side, {required String id}) {
  final QrCellColors(:origin, :cell, :columns, :colors) = cells;
  final rows = columns <= 0 ? 0 : colors.length ~/ columns;
  final pixels = Uint8List(columns * rows * 4);
  for (var i = 0; i < columns * rows; i++) {
    pixels.setAll(i * 4, [
      (colors[i] >> 16) & 0xFF,
      (colors[i] >> 8) & 0xFF,
      colors[i] & 0xFF,
      (colors[i] >> 24) & 0xFF,
    ]);
  }
  final png = QrPng.encode(QrImage(width: columns, height: rows, data: pixels, format: .rgba)).valueOrNull;
  final image = png == null
      ? ''
      : '<image href="data:image/png;base64,${base64Encode(png)}" x="${_number(origin.x * side)}" '
            'y="${_number(origin.y * side)}" width="${_number(columns * cell * side)}" '
            'height="${_number(rows * cell * side)}" preserveAspectRatio="none" style="image-rendering:pixelated"/>';
  final size = _number(side);
  return '<pattern id="$id" patternUnits="userSpaceOnUse" width="$size" height="$size">$image</pattern>';
}

String _pathData(QrPath path) {
  final data = StringBuffer();
  path.visit(
    moveTo: (x, y) => data.write('M${_number(x)} ${_number(y)}'),
    lineTo: (x, y) => data.write('L${_number(x)} ${_number(y)}'),
    cubicTo: (x1, y1, x2, y2, x, y) => data.write(
      'C${_number(x1)} ${_number(y1)} ${_number(x2)} ${_number(y2)} ${_number(x)} ${_number(y)}',
    ),
    close: () => data.write('Z'),
  );
  return data.toString();
}

/// Returns the red, the green and the blue of [color], as `#rrggbb`.
String _hex(QrColor color) => '#${(color & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

/// Returns the attribute [name] with the alpha of [color], or nothing if the color is opaque.
String _opacity(String name, QrColor color) {
  final alpha = (color >> 24) & 0xFF;
  return alpha == 0xFF ? '' : ' $name="${_number(alpha / 255)}"';
}

/// Writes [value] with no more than 3 decimals, and with no zeros at the end.
String _number(double value) {
  final fixed = value.toStringAsFixed(3);
  final trimmed = fixed.contains('.') ? fixed.replaceFirst(RegExp(r'\.?0+$'), '') : fixed;
  return trimmed == '-0' ? '0' : trimmed;
}
