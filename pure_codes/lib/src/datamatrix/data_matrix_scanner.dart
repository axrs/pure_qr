import 'package:pure_codes/src/core/bitmap.dart';
import 'package:pure_codes/src/core/gray_view.dart';
import 'package:pure_codes/src/core/image.dart';
import 'package:pure_codes/src/core/measured_image.dart';
import 'package:pure_codes/src/core/pyramid.dart';
import 'package:pure_codes/src/core/quad.dart';
import 'package:pure_codes/src/core/region.dart';
import 'package:pure_codes/src/datamatrix/code_outliner.dart';
import 'package:pure_codes/src/datamatrix/data_matrix_grid.dart';
import 'package:pure_codes/src/datamatrix/data_matrix_result.dart';
import 'package:pure_codes/src/datamatrix/data_matrix_size.dart';
import 'package:pure_codes/src/datamatrix/data_matrix_text_decoder.dart';
import 'package:pure_codes/src/datamatrix/data_matrix_words.dart';
import 'package:pure_codes/src/datamatrix/dotted_lines.dart';
import 'package:pure_codes/src/datamatrix/l_finder.dart';

/// The smallest side of the region of a code, in pixels.
const _minCodeSide = 10;

/// The largest number of regions that the scanner examines in one form of the image.
const _maxRegions = 400;

/// One size of the image, in gray and in black and white.
typedef _View = ({GrayView gray, Bitmap bitmap, int scale});

/// Finds the Data Matrix codes of one image.
final class DataMatrixScanner {
  /// The corners of the codes that the scanner found, clockwise, in the pixels of the image.
  final List<Quad> _found = [];

  /// Finds the codes one after the other. The scanner looks for the next code only when the caller needs it.
  ///
  /// The scanner uses a smaller copy of the image only if the copy before it has no code.
  Iterable<DataMatrixResult> scan(CodeImage image) sync* {
    final original = MeasuredImage.of(image);
    for (final (image: copy, :scale) in pyramidOf(original.gray)) {
      final measured = scale == 1 ? original : MeasuredImage.of(copy);
      final view = (gray: GrayView(copy), bitmap: measured.toBitmap(), scale: scale);
      for (final region in findRegions(view.bitmap, minSide: _minCodeSide, limit: _maxRegions)) {
        final outline = outlineOf(region);
        final middle = middleOf(outline);
        if (_found.any((code) => isInQuad(code, (x: middle.x * scale, y: middle.y * scale)))) continue;
        if (_readRegion(outline, view, isDark: region.isDark) case final result?) yield result;
      }
      if (_found.isNotEmpty) return;
    }
  }

  DataMatrixResult? _readRegion(Quad outline, _View view, {required bool isDark}) {
    for (final lines in findSolidLines(view.bitmap, outline, isDark: isDark)) {
      // Most shapes with two solid lines have no dotted lines. This test is fast, and the outline is slow.
      final dotted = findDottedCorners(lines, view.gray);
      if (dotted == null) continue;
      for (final cornersOf in [() => dotted, () => outlineCode(view.bitmap, lines, isDark: isDark)]) {
        final corners = cornersOf();
        if (corners == null) continue;
        if (_readQuad(corners, view, isInverted: !isDark) case final result?) return result;
      }
    }
    return null;
  }

  /// Reads the code with [corners], and then the same code as in a mirror.
  DataMatrixResult? _readQuad(Quad corners, _View view, {required bool isInverted}) {
    // The solid lines of a mirrored code are also on the left and at the bottom.
    final mirrored = [corners[2], corners[1], corners[0], corners[3]];
    for (final quad in [corners, mirrored]) {
      for (final match in matchSizes(quad, view.gray, isInverted: isInverted)) {
        final grid = fitGrid(match, view.gray, isInverted: isInverted);
        final content = _readContent(grid, view.gray, isInverted: isInverted);
        if (content != null) return _resultOf(grid, content, view, isInverted: isInverted);
      }
    }
    return null;
  }

  DataMatrixResult _resultOf(
    DataMatrixGrid grid,
    _Content content,
    _View view, {
    required bool isInverted,
  }) {
    final corners = [for (final (:x, :y) in grid.map.corners) (x: x * view.scale, y: y * view.scale)];
    final isMirrored = areaOf(corners) < 0;
    _found.add(isMirrored ? corners.reversed.toList() : corners);
    return DataMatrixResult(
      text: content.text,
      corners: corners,
      rows: grid.size.rows,
      columns: grid.size.columns,
      isGs1: content.isGs1,
      repairedWords: content.repairedWords,
      isMirrored: isMirrored,
      isInverted: isInverted,
    );
  }
}

/// The text of a code, and the number of words that had damage.
typedef _Content = ({String text, bool isGs1, int repairedWords});

_Content? _readContent(DataMatrixGrid grid, GrayView gray, {required bool isInverted}) {
  final size = grid.size;
  for (final words in readWords(grid, gray, isInverted: isInverted)) {
    // In the largest size, the data does not fill the last row of words. Some encoders start a new row for the parity.
    for (final shift in {0, size.dataWords % size.blocks}) {
      if (_decode(size, words, shift: shift) case final content?) return content;
    }
  }
  return null;
}

/// Repairs the blocks and returns the text. The parity words of a block start [shift] words after the usual position.
_Content? _decode(DataMatrixSize size, List<int> words, {required int shift}) {
  final data = List.filled(size.dataWords, 0);
  var repairedWords = 0;
  for (var block = 0; block < size.blocks; block++) {
    final errors = _repairBlock(size, words, block: block, shift: shift, out: data);
    if (errors == null) return null;
    repairedWords += errors;
  }
  final text = dataMatrixTextOf(data);
  return text == null || text.isEmpty
      ? null
      : (text: text, isGs1: data.first == DataMatrixWord.fnc1, repairedWords: repairedWords);
}

/// Writes the correct data words of a [block] to [out], and returns the number of words that had damage.
///
/// Returns `null` if there is too much damage.
int? _repairBlock(
  DataMatrixSize size,
  List<int> words, {
  required int block,
  required int shift,
  required List<int> out,
}) {
  final DataMatrixSize(:blocks, :dataWords) = size;
  final parity = size.parityWords ~/ blocks;
  final positions = [
    for (var i = block; i < dataWords; i += blocks) i,
    for (var i = dataWords + (block - dataWords + shift) % blocks; i < words.length; i += blocks) i,
  ];
  final own = [for (final position in positions) words[position]];
  final repaired = kDataMatrixField.repair(own, parity);
  if (repaired == null) return null;
  final errors = own.indexed.where((entry) => entry.$2 != repaired[entry.$1]).length;
  // One word must stay for the check. Without it, damage can give a wrong text.
  if (2 * errors >= parity) return null;
  for (final (i, position) in positions.take(own.length - parity).indexed) {
    out[position] = repaired[i];
  }
  return errors;
}
