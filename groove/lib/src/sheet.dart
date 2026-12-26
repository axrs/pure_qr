import 'dart:convert';
import 'dart:typed_data';

import 'groove_disc.dart';
import 'groove_size.dart';

/// A disc on a sheet of paper. The sizes are in millimeters.
typedef PlacedDisc = ({GrooveDisc disc, double x, double y, double diameter, String caption});

/// The width of the paper A4.
const double paperWidth = 210;

/// The height of the paper A4.
const double paperHeight = 297;

/// A sheet with discs that is ready to print.
final class GrooveSheet {
  /// Creates a sheet with [discs].
  const GrooveSheet(this.discs);

  /// Puts one [disc] near the top of the paper, so that it is also on the shorter paper of America.
  GrooveSheet.single(GrooveDisc disc, double diameter, String caption)
    : discs = [(disc: disc, x: paperWidth / 2, y: 20 + diameter / 2, diameter: diameter, caption: caption)];

  /// The discs.
  final List<PlacedDisc> discs;

  /// Draws the sheet as an SVG image.
  String toSvg() {
    final out = StringBuffer(
      '<svg xmlns="http://www.w3.org/2000/svg" width="${paperWidth}mm" height="${paperHeight}mm" '
      'viewBox="0 0 $paperWidth $paperHeight">',
    );
    for (final placed in discs) {
      final top = placed.y + placed.diameter / 2 + 9;
      out
        ..write('<g transform="translate(${placed.x} ${placed.y})">${discShapes(placed.disc, placed.diameter)}</g>')
        ..write('<text x="${placed.x}" y="$top" font-size="3.6" text-anchor="middle" ')
        ..write('font-family="Arial, sans-serif">${const HtmlEscape().convert(placed.caption)}</text>');
    }
    return (out..write('</svg>')).toString();
  }

  /// Draws the sheet as a PDF file, which each device prints in the correct size.
  Uint8List toPdf() {
    const points = 72 / 25.4;
    final page = StringBuffer('$points 0 0 $points 0 0 cm\n');
    for (final placed in discs) {
      _drawPdf(page, placed);
    }
    return _pdfFile(page.toString(), paperWidth * points, paperHeight * points);
  }
}

/// Draws a [disc] of a [diameter] as SVG shapes with the center (0, 0).
String discShapes(GrooveDisc disc, double diameter) {
  final radius = diameter / 2;
  final out = StringBuffer('<path fill="#000" d="');
  for (final shape in disc.turnShapes) {
    for (var i = 0; i < shape.length; i += 2) {
      out.write('${i == 0 ? 'M' : 'L'}${_number(shape[i] * radius)} ${_number(shape[i + 1] * radius)}');
    }
    out.write('Z');
  }
  out
    ..write('"/><circle r="${_number(hubRadius * radius)}" fill="#000"/>')
    ..write('<circle r="${_number((1 + rimInner) / 2 * radius)}" fill="none" stroke="#000" ')
    ..write('stroke-width="${_number((1 - rimInner) * radius)}"/>');
  return out.toString();
}

String _number(double value) => value.toStringAsFixed(2);

void _drawPdf(StringBuffer page, PlacedDisc placed) {
  final radius = placed.diameter / 2;
  // The y axis of a PDF points up.
  final y = paperHeight - placed.y;
  page.write('q 1 0 0 1 ${_number(placed.x)} ${_number(y)} cm\n');
  for (final shape in placed.disc.turnShapes) {
    for (var i = 0; i < shape.length; i += 2) {
      page.write('${_number(shape[i] * radius)} ${_number(-shape[i + 1] * radius)} ${i == 0 ? 'm' : 'l'}\n');
    }
    page.write('h f\n');
  }
  _pdfCircle(page, hubRadius * radius);
  page.write('f\n${_number((1 - rimInner) * radius)} w\n');
  _pdfCircle(page, (1 + rimInner) / 2 * radius);
  page.write('S Q\n');
  // This is the average width of a letter, which is good enough to put the text in the center.
  final width = placed.caption.length * 3.6 * 0.5;
  final text = placed.caption.replaceAll(RegExp(r'[^\x20-\x7e]|[()\\]'), ' ');
  page.write('BT /F 3.6 Tf ${_number(placed.x - width / 2)} ${_number(y - radius - 9)} Td ($text) Tj ET\n');
}

void _pdfCircle(StringBuffer page, double radius) {
  final r = _number(radius);
  final m = _number(-radius);
  // The distance of the control points that makes a curve almost round.
  final c = _number(0.5522848 * radius);
  final d = _number(-0.5522848 * radius);
  page.write('$r 0 m $r $c $c $r 0 $r c $d $r $m $c $m 0 c $m $d $d $m 0 $m c $c $m $r $d $r 0 c h\n');
}

Uint8List _pdfFile(String content, double width, double height) {
  final box = '[0 0 ${_number(width)} ${_number(height)}]';
  final objects = [
    '<< /Type /Catalog /Pages 2 0 R /ViewerPreferences << /PrintScaling /None >> >>',
    '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
    '<< /Type /Page /Parent 2 0 R /MediaBox $box /Contents 4 0 R /Resources << /Font << /F 5 0 R >> >> >>',
    '<< /Length ${content.length} >>\nstream\n$content\nendstream',
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
  ];
  final file = StringBuffer('%PDF-1.4\n');
  final starts = <int>[];
  for (var i = 0; i < objects.length; i++) {
    starts.add(file.length);
    file.write('${i + 1} 0 obj\n${objects[i]}\nendobj\n');
  }
  final table = file.length;
  file.write('xref\n0 ${objects.length + 1}\n0000000000 65535 f \n');
  for (final start in starts) {
    file.write('${'$start'.padLeft(10, '0')} 00000 n \n');
  }
  file.write('trailer << /Size ${objects.length + 1} /Root 1 0 R >>\nstartxref\n$table\n%%EOF\n');
  return ascii.encode(file.toString());
}
