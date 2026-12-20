import 'dart:typed_data';

import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/debug.dart';
import 'package:pure_qr/src/info.dart';
import 'package:pure_qr/src/penalty.dart';

/// A mask condition: returns `true` if the module at ([x], [y]) should be
/// inverted.
typedef MaskPattern = bool Function(int x, int y);

/// The eight QR mask patterns (ISO/IEC 18004:2024 §7.8.2 Table 10),
/// indexed by mask pattern reference 0..7.
final List<MaskPattern> patterns = [
  (x, y) => (x + y).isEven,
  (x, y) => y.isEven,
  (x, y) => x % 3 == 0,
  (x, y) => (x + y) % 3 == 0,
  (x, y) => (y ~/ 2 + x ~/ 3).isEven,
  (x, y) => ((x * y) % 2) + ((x * y) % 3) == 0,
  (x, y) => (((x * y) % 2) + ((x * y) % 3)).isEven,
  (x, y) => (((x + y) % 2) + ((x * y) % 3)).isEven,
];

/// Draws the function patterns of a QR code: finder, alignment, and timing
/// patterns plus format and version information.
///
/// Data modules are left undefined so [zigzag] can identify them. When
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
  _drawInformation(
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
void _drawInformation(Bitmap code, {required int version, required int formatBits, required bool test}) {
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

/// Walks the data modules of template [tpl] in the QR zigzag placement
/// order (ISO/IEC 18004:2024 §7.7.3), skipping defined function modules.
///
/// Invokes [fn] for each data module with its coordinates and the value of
/// mask pattern [maskIdx] at that position.
void zigzag({
  required Bitmap tpl,
  required int maskIdx,
  required void Function(int x, int y, bool mask) fn,
}) {
  final pattern = patterns[maskIdx];
  for (final position in _dataPositions(tpl)) {
    final x = position & 0xFFFF;
    final y = position >> 16;
    fn(x, y, pattern(x, y));
  }
}

/// Returns the position of each data module of [tpl] in the zigzag order, as `y << 16 | x`.
Uint32List _dataPositions(Bitmap tpl) {
  final size = tpl.height;
  final positions = Uint32List(size * size);
  var count = 0;
  var up = true;
  for (var right = size - 1; right > 0; right -= 2) {
    // The column 6 has a timing pattern.
    if (right == 6) right = 5;
    for (var i = 0; i < size; i++) {
      final y = up ? size - 1 - i : i;
      if (!tpl.isDefined(x: right, y: y)) positions[count++] = y << 16 | right;
      if (!tpl.isDefined(x: right - 1, y: y)) positions[count++] = y << 16 | (right - 1);
    }
    up = !up;
  }
  // This is a copy, and not a view. See the note about views in GUIDELINES.md.
  return positions.sublist(0, count);
}

/// Draws a complete QR code bitmap from encoded [data] (see `encodeBytes`)
/// using mask pattern [maskIdx].
///
/// When [test] is `true`, format/version bits are left blank for mask
/// penalty evaluation. Throws an [Exception] if [data] does not fill the
/// symbol exactly.
Bitmap drawQR({
  required int version,
  required ErrorCorrection ecc,
  required Uint8List data,
  required int maskIdx,
  bool test = false,
}) {
  qrLog(() => 'drawQR(version: $version, ecc: $ecc, mask: $maskIdx)');
  return _Canvas(version: version, data: data).draw(ecc: ecc, maskIdx: maskIdx, test: test);
}

/// Calculates the mask penalty score of bitmap [b] per ISO/IEC 18004:2024
/// §7.8.3: adjacent same-color runs, 2x2 blocks, finder-like patterns, and
/// dark-module proportion. Lower is better.
int calculatePenalty(Bitmap b) => penaltyOf(rows: b, columns: b.transpose());

/// Draws a complete QR code bitmap, selecting the mask pattern with the
/// lowest [calculatePenalty] score when [maskIdx] is `null`.
Bitmap drawQRBest({
  required int version,
  required ErrorCorrection ecc,
  required Uint8List data,
  int? maskIdx,
}) {
  final canvas = _Canvas(version: version, data: data);
  qrLog(() => 'drawQRBest(version: $version, ecc: $ecc, mask: ${maskIdx ?? 'search'})');
  return canvas.draw(ecc: ecc, maskIdx: maskIdx ?? canvas.findBestMask());
}

/// A code with its data modules, but with no mask and no format information.
///
/// The code is drawn one time. A mask then changes 32 modules at a time.
class _Canvas {
  /// Draws [data] in a code of [version].
  ///
  /// Throws an [Exception] if the code is too small for [data].
  factory _Canvas({required int version, required Uint8List data}) {
    // With `test`, the template is the same for all the levels and masks, and it is equal to its transpose.
    final template = drawTemplate(version: version, ecc: .low, maskIdx: 0, test: true);
    final columns = Uint32List.fromList(template.valueWords);
    _placeData(data, template: template, columns: columns);
    return _Canvas._(version: version, template: template, columns: columns);
  }

  _Canvas._({required this.version, required this._template, required this._columns});

  /// The version of the code.
  final int version;

  /// The function patterns and the data. Only the function patterns are defined.
  final Bitmap _template;

  /// The values of the transpose of the code.
  final Uint32List _columns;

  static void _placeData(Uint8List data, {required Bitmap template, required Uint32List columns}) {
    final rows = template.valueWords;
    final perRow = template.wordsPerRow;
    final positions = _dataPositions(template);
    if (8 * data.length > positions.length) throw Exception('QR: bytes left after draw');
    for (var i = 0; i < 8 * data.length; i++) {
      if ((data[i >> 3] >> (7 - (i & 7))) & 1 == 0) continue;
      final x = positions[i] & 0xFFFF;
      final y = positions[i] >> 16;
      rows[y * perRow + (x >> 5)] |= 1 << (x & 31);
      columns[x * perRow + (y >> 5)] |= 1 << (y & 31);
    }
  }

  /// Returns the index of the mask with the lowest penalty.
  int findBestMask() {
    final rows = Bitmap(width: _template.width, height: _template.width);
    final columns = Bitmap(width: _template.width, height: _template.width);
    var best = 0;
    var bestPenalty = double.infinity;
    for (var maskIdx = 0; maskIdx < patterns.length; maskIdx++) {
      _writeMasked(_template.valueWords, masks: _rowMasks[maskIdx], out: rows);
      _writeMasked(_columns, masks: _columnMasks[maskIdx], out: columns);
      final penalty = penaltyOf(rows: rows, columns: columns);
      if (penalty >= bestPenalty) continue;
      best = maskIdx;
      bestPenalty = penalty.toDouble();
    }
    return best;
  }

  /// Returns the code with a mask and its format information, or with light modules there if [test] is `true`.
  Bitmap draw({required ErrorCorrection ecc, required int maskIdx, bool test = false}) {
    final size = _template.width;
    final code = Bitmap(width: size, height: size)..rectV(c: (x: 0, y: 0), size: (width: size, height: size), v: false);
    _writeMasked(_template.valueWords, masks: _rowMasks[maskIdx], out: code);
    final formatBits = QrInfo.formatBits(ecc: ecc, maskIdx: maskIdx);
    _drawInformation(code, version: version, formatBits: formatBits, test: test);
    return code;
  }

  /// Writes [values] to [out], and inverts the data modules that the mask selects.
  void _writeMasked(Uint32List values, {required Uint32List masks, required Bitmap out}) {
    final perRow = _template.wordsPerRow;
    final defined = _template.definedWords;
    final target = out.valueWords;
    for (var y = 0; y < out.height; y++) {
      final base = y * perRow;
      final maskBase = y % _maskRows * _maskWords;
      for (var i = 0; i < perRow; i++) {
        final tail = i == perRow - 1 ? out.tailMask : 0xFFFFFFFF;
        target[base + i] = values[base + i] ^ (masks[maskBase + i % _maskWords] & ~defined[base + i] & tail);
      }
    }
  }
}

// Each mask repeats after 12 modules in the two directions. Thus 12 rows of 3 words (96 modules) describe all of it.
const int _maskRows = 12;
const int _maskWords = 3;

/// The modules that each mask inverts, 32 modules in a word.
final List<Uint32List> _rowMasks = [for (final pattern in patterns) _packMask(pattern)];

/// The same as [_rowMasks], for the transpose of a code.
final List<Uint32List> _columnMasks = [for (final pattern in patterns) _packMask((x, y) => pattern(y, x))];

Uint32List _packMask(MaskPattern pattern) {
  final words = Uint32List(_maskRows * _maskWords);
  for (var y = 0; y < _maskRows; y++) {
    for (var x = 0; x < 32 * _maskWords; x++) {
      if (pattern(x, y)) words[y * _maskWords + (x >> 5)] |= 1 << (x & 31);
    }
  }
  return words;
}
