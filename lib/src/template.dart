import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/info.dart';

/// Draws the function patterns of a QR code: finder, alignment, and timing
/// patterns plus format and version information.
///
/// Data modules are left undefined so `zigzag` can identify them. When
/// [test] is `true`, format/version bits are drawn as reserved (all white)
/// placeholders for mask penalty evaluation.
Bitmap drawTemplate({
  required int version,
  required ErrorCorrection ecc,
  required int maskIdx,
  bool test = false,
}) {
  final size = QrInfo.size(version: version);
  final template = Bitmap(width: size, height: size);
  _drawFinders(template);
  _drawAlignments(template, version: version);
  for (var i = 0; i < size; i++) {
    if (!template.isDefined(x: i, y: 6)) template.set(x: i, y: 6, v: i.isEven);
    if (!template.isDefined(x: 6, y: i)) template.set(x: 6, y: i, v: i.isEven);
  }
  drawInformation(
    template,
    version: version,
    formatBits: QrInfo.formatBits(ecc: ecc, maskIdx: maskIdx),
    test: test,
  );
  return template;
}

void _drawFinders(Bitmap template) {
  final last = template.width - 7;
  for (final (x, y) in [(0, 0), (last, 0), (0, last)]) {
    // The light separator is only on the sides that are in the code.
    template.rectV(c: (x: x == 0 ? 0 : x - 1, y: y == 0 ? 0 : y - 1), size: (width: 8, height: 8), v: false);
    _drawSquares(template, x: x, y: y, size: 7);
  }
}

void _drawAlignments(Bitmap template, {required int version}) {
  final positions = QrInfo.alignmentPatterns(version: version);
  for (final y in positions) {
    for (final x in positions) {
      if (!template.isDefined(x: x, y: y)) _drawSquares(template, x: x - 2, y: y - 2, size: 5);
    }
  }
}

/// Draws a dark square of [size] modules, a light ring in it, and a dark center.
void _drawSquares(Bitmap template, {required int x, required int y, required int size}) {
  template
    ..rectV(c: (x: x, y: y), size: (width: size, height: size), v: true)
    ..rectV(c: (x: x + 1, y: y + 1), size: (width: size - 2, height: size - 2), v: false)
    ..rectV(c: (x: x + 2, y: y + 2), size: (width: size - 4, height: size - 4), v: true);
}

/// Draws the format and the version information. If [test] is `true`, all these modules are light.
void drawInformation(Bitmap code, {required int version, required int formatBits, required bool test}) {
  final size = code.width;
  final format = test ? 0 : formatBits;
  for (var i = 0; i < 15; i++) {
    final bit = (format >> i) & 1 == 1;
    // The column 6 and the row 6 have the timing patterns.
    final near = i < 6 ? i : i + 1;
    code
      ..set(x: 8, y: i < 8 ? near : size - 15 + i, v: bit)
      ..set(x: i < 8 ? size - 1 - i : (i == 8 ? 7 : 14 - i), y: 8, v: bit);
  }
  code.set(x: 8, y: size - 8, v: !test);

  if (version >= 7) _drawVersion(code, versionBits: test ? 0 : QrInfo.versionBits(version: version));
}

void _drawVersion(Bitmap code, {required int versionBits}) {
  for (var i = 0; i < 18; i++) {
    final bit = (versionBits >> i) & 1 == 1;
    final near = i ~/ 3;
    final far = i % 3 + code.width - 11;
    code
      ..set(x: far, y: near, v: bit)
      ..set(x: near, y: far, v: bit);
  }
}
