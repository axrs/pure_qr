import 'package:pure_codes/src/aztec/aztec_grid.dart';
import 'package:pure_codes/src/aztec/aztec_layout.dart';
import 'package:pure_codes/src/aztec/aztec_result.dart';
import 'package:pure_codes/src/aztec/aztec_text_decoder.dart';
import 'package:pure_codes/src/aztec/bullseye_finder.dart';
import 'package:pure_codes/src/aztec/grid_grower.dart';
import 'package:pure_codes/src/aztec/mode_reader.dart';
import 'package:pure_codes/src/core/bitmap.dart';
import 'package:pure_codes/src/core/gray_view.dart';
import 'package:pure_codes/src/core/image.dart';
import 'package:pure_codes/src/core/measured_image.dart';
import 'package:pure_codes/src/core/pyramid.dart';
import 'package:pure_codes/src/core/quad.dart';
import 'package:pure_codes/src/core/region.dart';
import 'package:pure_codes/src/core/ring_frame.dart';
import 'package:pure_codes/src/core/sharpen.dart';
import 'package:pure_codes/src/core/soft_modules.dart';

/// The largest number of centers that the scanner examines in one form of the image.
const _maxCenters = 60;

/// The largest side of the squares of a center, in comparison with the side of a module on a row.
const _maxSquare = 14;

/// One size of the image, in gray and in black and white.
typedef _View = ({GrayView gray, Bitmap bitmap, int scale});

/// Finds the Aztec codes of one image.
final class AztecScanner {
  /// The corners of the codes that the scanner found, clockwise, in the pixels of the image.
  final List<Quad> _found = [];

  /// Finds the codes one after the other. The scanner looks for the next code only when the caller needs it.
  ///
  /// The scanner uses a smaller copy of the image only if the copy before it has no code.
  Iterable<AztecResult> scan(CodeImage image) sync* {
    final original = MeasuredImage.of(image);
    for (final (image: copy, :scale) in pyramidOf(original.gray)) {
      final measured = scale == 1 ? original : MeasuredImage.of(copy);
      final view = (gray: GrayView(copy), bitmap: measured.toBitmap(), scale: scale);
      for (final center in findBullseyes(view.bitmap).take(_maxCenters)) {
        final point = (x: center.x.toDouble() * scale, y: center.y.toDouble() * scale);
        if (_found.any((code) => isInQuad(code, point))) continue;
        if (_readCode(center, view) case final result?) yield result;
      }
      if (_found.isNotEmpty) return;
    }
  }

  AztecResult? _readCode(Bullseye center, _View view) {
    for (final grid in _gridsOf(center, view)) {
      final mode = readMode(grid, view.gray, isInverted: center.isInverted);
      if (mode == null) continue;
      final grown = growGrid(mode.grid, view.gray, mode.layout, isInverted: center.isInverted);
      final content = _readContent(mode, grown, view.gray, isInverted: center.isInverted);
      if (content == null) continue;
      return _resultOf(mode, grown, content, isInverted: center.isInverted, scale: view.scale);
    }
    return null;
  }

  AztecResult _resultOf(
    AztecCenter mode,
    AztecGrid grid,
    _Content content, {
    required bool isInverted,
    required int scale,
  }) {
    final layout = mode.layout;
    final corners = [for (final (:x, :y) in grid.squareOf(layout.size / 2)) (x: x * scale, y: y * scale)];
    final isMirrored = mode.orientation >= kAztecOrientations ~/ 2;
    _found.add(isMirrored ? corners.reversed.toList() : corners);
    return AztecResult(
      text: content.text,
      corners: corners,
      size: layout.size,
      layers: layout.layers,
      isCompact: layout.isCompact,
      repairedWords: content.repairedWords,
      isMirrored: isMirrored,
      isInverted: isInverted,
    );
  }
}

/// Returns the grids from two squares of the center. The larger square is better, but its edge can have damage.
Iterable<AztecGrid> _gridsOf(Bullseye center, _View view) sync* {
  for (final (x, reach) in [(center.ring, 3.5), (center.innerRing, 2.5)]) {
    final region = regionAt(view.bitmap, x: x, y: center.y, maxSide: (_maxSquare * center.moduleSide).ceil());
    if (region == null) continue;
    final quad = quadOf(outlineOf(region));
    if (quad == null || !isInQuad(quad, (x: center.x + 0.5, y: center.y + 0.5))) continue;
    final edges = RingEdges(quad, isDark: region.isDark, bitmap: view.bitmap, gray: view.gray);
    yield AztecGrid(edges.straight?.corners ?? quad, reach: reach);
  }
}

/// The text of a code, and the number of words that had damage.
typedef _Content = ({String text, int repairedWords});

/// Reads the content from the modules as they are, and then with more contrast between them.
_Content? _readContent(AztecCenter center, AztecGrid grid, GrayView gray, {required bool isInverted}) {
  final size = center.layout.size;
  final values = grid.read(gray, size: size);
  for (final read in [() => values, () => sharpen(values, size: size)]) {
    final colors = SoftModules.of(read(), size: size, isInverted: isInverted).colors;
    if (_decode(_wordsOf(center.layout, colors), center) case final content?) return content;
  }
  return null;
}

_Content? _decode(List<int> words, AztecCenter center) {
  final AztecCenter(:layout, :dataWords) = center;
  final parity = words.length - dataWords;
  final repaired = layout.field.repair(words, parity);
  if (repaired == null) return null;
  final repairedWords = words.indexed.where((entry) => entry.$2 != repaired[entry.$1]).length;
  // One word must stay for the check. Without it, damage can give a wrong text.
  if (2 * repairedWords >= parity) return null;
  final text = aztecTextOf(repaired.sublist(0, dataWords), wordBits: layout.wordBits);
  return text == null ? null : (text: text, repairedWords: repairedWords);
}

/// Returns the words of the code from the [colors] of its modules.
List<int> _wordsOf(AztecLayout layout, List<double> colors) {
  final AztecLayout(:wordBits, :wordCount, :bitCount, :data) = layout;
  final free = bitCount - wordCount * wordBits;
  final words = List.filled(wordCount, 0);
  for (var i = free; i < bitCount; i++) {
    final word = (i - free) ~/ wordBits;
    words[word] = words[word] << 1 | (colors[data[i]] > 0 ? 1 : 0);
  }
  return words;
}
