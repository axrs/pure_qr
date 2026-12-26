import 'package:pure_codes/src/barcode/line_elements.dart';
import 'package:pure_codes/src/barcode/scan_line.dart';
import 'package:pure_codes/src/core/gray_view.dart';
import 'package:pure_codes/src/core/image.dart';
import 'package:pure_codes/src/core/image_point.dart';
import 'package:pure_codes/src/core/measured_image.dart';
import 'package:pure_codes/src/core/module_map.dart';
import 'package:pure_codes/src/core/quad.dart';
import 'package:pure_codes/src/pdf417/bar_tracker.dart';
import 'package:pure_codes/src/pdf417/guard_finder.dart';
import 'package:pure_codes/src/pdf417/pdf417_layout.dart';
import 'package:pure_codes/src/pdf417/pdf417_reader.dart';
import 'package:pure_codes/src/pdf417/pdf417_result.dart';
import 'package:pure_codes/src/pdf417/pdf417_text_decoder.dart';
import 'package:pure_codes/src/pdf417/prime_field.dart';

/// The contrasts for [LineElements.find]. The first is for noise, and the second is for thin bars with blur.
const _contrasts = [0.3, 0.12];

/// The blur to remove from the lines, in modules.
const _blurs = [0.0, 0.6, 0.75];

/// The largest number of times that the scanner tries to read the same area.
const _maxAttempts = 4;

/// The smallest side of a code, in modules. The standard needs 3 rows of 3 modules, but a tilt makes them smaller.
const _minSide = 3;

/// Finds the PDF417 codes of one image.
final class Pdf417Scanner {
  /// The areas that the scanner examined, with the number of times. A code that it read has the largest number.
  final List<({Quad quad, int attempts})> _areas = [];

  /// Finds the codes one after the other. The scanner looks for the next code only when the caller needs it.
  Iterable<Pdf417Result> scan(CodeImage image) sync* {
    final gray = GrayView(MeasuredImage.of(image).gray);
    for (final line in scanLinesOf(gray.width, gray.height)) {
      final values = line.read(gray);
      for (final contrast in _contrasts) {
        final guards = findGuards(line, .find(values, contrast: contrast)).toList();
        for (final guard in guards) {
          if (_readBetween(guard, gray) case final result?) yield result;
        }
        if (guards.isNotEmpty) break;
      }
    }
  }

  Pdf417Result? _readBetween(GuardPair guard, GrayView gray) {
    final (:start, :end, :startModule, :endModule) = guard;
    if (_attemptsAt((x: (start.x + end.x) / 2, y: (start.y + end.y) / 2)) >= _maxAttempts) return null;
    final ahead = (x: 2 * end.x - start.x, y: 2 * end.y - start.y);
    final left = trackBar(gray, start, across: end, width: 8 * startModule);
    final right = trackBar(gray, end, across: ahead, width: 7 * endModule);
    if (left == null || right == null) return null;
    final corners = [left.top, right.top, right.bottom, left.bottom];
    if (!_canBeCode(corners, module: startModule)) return null;
    // A line through the first or the last row can be outside the known area, so examine the middle of the code also.
    final attempts = _attemptsAt(middleOf(corners));
    if (attempts >= _maxAttempts) return null;
    final result = _readCorners(corners, gray, module: (startModule + endModule) / 2);
    _areas.add((quad: corners, attempts: result == null ? attempts + 1 : _maxAttempts));
    return result;
  }

  /// Returns the number of times that the scanner examined the area around [point].
  int _attemptsAt(ImagePoint point) => _areas
      .where((area) => isInQuad(area.quad, point))
      .fold(0, (most, area) => area.attempts > most ? area.attempts : most);
}

/// Returns `true` if each corner turns to the right, and the two sides are long enough for a code.
bool _canBeCode(Quad corners, {required double module}) {
  for (var i = 0; i < 4; i++) {
    final (before, corner, after) = (corners[(i + 3) % 4], corners[i], corners[(i + 1) % 4]);
    if (distanceBetween(corner, after) < _minSide * module) return false;
    if (areaOf([before, corner, after]) < _minSide * module * module) return false;
  }
  return true;
}

/// Reads the code between [corners], first from the lines as they are, and then with the blur removed.
Pdf417Result? _readCorners(Quad corners, GrayView gray, {required double module}) {
  for (final blur in _blurs) {
    final reader = Pdf417Reader(gray, corners, module: module, blur: blur);
    final layout = reader.readLayout();
    if (layout == null) continue;
    if (_readWith(reader, layout) case final result?) return result;
    final corrected = reader.correctedCorners(layout);
    if (corrected == null || !_canBeCode(corrected, module: module)) continue;
    final second = Pdf417Reader(gray, corrected, module: module, blur: blur);
    if (_readWith(second, layout) case final result?) return result;
  }
  return null;
}

Pdf417Result? _readWith(Pdf417Reader reader, Pdf417Layout layout) {
  final (:columns, :rows, :level) = layout;
  final words = reader.readWords(layout);
  final repaired = repairWords(words, parityCountOf(level));
  final text = repaired == null ? null : _textOf(repaired, words.length - parityCountOf(level));
  if (repaired == null || text == null || text.isEmpty) return null;
  return Pdf417Result(
    text: text,
    corners: _outerCorners(reader.corners, columns),
    rows: rows,
    columns: columns,
    errorLevel: level,
    repairedWords: words.indexed.where((entry) => entry.$2 != repaired[entry.$1]).length,
  );
}

/// Returns the text of the first [count] words. The first of them is the number of the words with data.
String? _textOf(List<int> words, int count) {
  final length = words.first;
  return length < 1 || length > count ? null : pdf417TextOf(words.sublist(1, length));
}

/// Returns the corners of the code from the middles of its two wide bars.
Quad _outerCorners(Quad corners, int columns) {
  final width = widthOf(columns).toDouble();
  final (left, right) = (4.0, width - 14.5);
  final map = ModuleMap(
    corners: corners,
    modules: [(x: left, y: 0), (x: right, y: 0), (x: right, y: 1), (x: left, y: 1)],
  );
  return [map.pointAt(0, 0), map.pointAt(width, 0), map.pointAt(width, 1), map.pointAt(0, 1)];
}
