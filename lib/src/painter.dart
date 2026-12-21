import 'dart:typed_data';

import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/code_layout.dart';
import 'package:pure_qr/src/debug.dart';
import 'package:pure_qr/src/info.dart';
import 'package:pure_qr/src/masks.dart';
import 'package:pure_qr/src/penalty.dart';
import 'package:pure_qr/src/template.dart';
import 'package:pure_qr/src/transpose.dart';

export 'package:pure_qr/src/masks.dart' show MaskPattern, patterns;
export 'package:pure_qr/src/template.dart' show drawTemplate;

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
  final bitsPerRow = 32 * tpl.wordsPerRow;
  for (final position in dataPositionsOf(tpl)) {
    final x = position % bitsPerRow;
    final y = position ~/ bitsPerRow;
    fn(x, y, pattern(x, y));
  }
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
int calculatePenalty(Bitmap b) => penaltyOf(rows: _withoutMask(b), columns: _withoutMask(b.transpose()));

MaskedCode _withoutMask(Bitmap code) {
  final Bitmap(:width, :height, :valueWords) = code;
  return (width: width, height: height, values: valueWords, mask: Uint32List(height * code.wordsPerRow));
}

/// Draws a complete QR code bitmap, selecting the mask pattern with the
/// lowest [calculatePenalty] score when [maskIdx] is `null`.
Bitmap drawQRBest({
  required int version,
  required ErrorCorrection ecc,
  required Uint8List data,
  int? maskIdx,
}) => drawBestCode(version: version, ecc: ecc, data: data, maskIdx: maskIdx).code;

/// Does the same as [drawQRBest], and also returns the selected mask.
({Bitmap code, int mask}) drawBestCode({
  required int version,
  required ErrorCorrection ecc,
  required Uint8List data,
  int? maskIdx,
}) {
  final canvas = _Canvas(version: version, data: data);
  qrLog(() => 'drawQRBest(version: $version, ecc: $ecc, mask: ${maskIdx ?? 'search'})');
  final mask = maskIdx ?? canvas.findBestMask();
  return (code: canvas.draw(ecc: ecc, maskIdx: mask), mask: mask);
}

/// A code with its data modules, but with no mask and no format information.
///
/// The code is drawn one time. A mask then changes 32 modules at a time.
class _Canvas {
  /// Draws [data] in a code of [version].
  ///
  /// Make sure that the code of [version] has a module for each bit of [data].
  factory _Canvas({required int version, required Uint8List data}) {
    final layout = CodeLayout.of(version: version);
    return _Canvas._(version: version, layout: layout, rows: _placeData(data, layout));
  }

  _Canvas._({required this.version, required this._layout, required this._rows});

  /// The version of the code.
  final int version;

  final CodeLayout _layout;

  /// The function patterns and the data.
  final Uint32List _rows;

  static Uint32List _placeData(Uint8List data, CodeLayout layout) {
    final positions = layout.positions;
    final rows = Uint32List.fromList(layout.template.valueWords);
    var next = 0;
    for (var i = 0; i < data.length; i++) {
      final word = data[i];
      for (var bit = 7; bit >= 0; bit--) {
        final position = positions[next++];
        rows[position >> 5] |= ((word >> bit) & 1) << (position & 31);
      }
    }
    return rows;
  }

  /// Returns the index of the mask with the lowest penalty.
  int findBestMask() {
    final CodeLayout(:template, :rowMasks, :columnMasks) = _layout;
    final size = template.width;
    final columns = Uint32List(_rows.length);
    transposeWords(_rows, width: size, height: size, out: columns);
    var best = 0;
    var bestPenalty = double.infinity;
    for (var maskIdx = 0; maskIdx < patterns.length; maskIdx++) {
      final penalty = penaltyOf(
        rows: (width: size, height: size, values: _rows, mask: rowMasks[maskIdx]),
        columns: (width: size, height: size, values: columns, mask: columnMasks[maskIdx]),
      );
      if (penalty >= bestPenalty) continue;
      best = maskIdx;
      bestPenalty = penalty.toDouble();
    }
    return best;
  }

  /// Returns the code with a mask and its format information, or with light modules there if [test] is `true`.
  Bitmap draw({required ErrorCorrection ecc, required int maskIdx, bool test = false}) {
    final size = _layout.template.width;
    final code = Bitmap(width: size, height: size)..rectV(c: (x: 0, y: 0), size: (width: size, height: size), v: false);
    code.valueWords.setAll(0, applyMask(_rows, _layout.rowMasks[maskIdx]));
    final formatBits = QrInfo.formatBits(ecc: ecc, maskIdx: maskIdx);
    drawInformation(code, version: version, formatBits: formatBits, test: test);
    return code;
  }
}
