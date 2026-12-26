import 'package:pure_codes/src/barcode/scan_line.dart';
import 'package:pure_codes/src/core/gray_view.dart';
import 'package:pure_codes/src/core/image.dart';
import 'package:pure_codes/src/core/image_point.dart';
import 'package:pure_codes/src/core/measured_image.dart';
import 'package:pure_codes/src/core/module_map.dart';
import 'package:pure_codes/src/core/pyramid.dart';
import 'package:pure_codes/src/maxicode/maxi_code_carrier.dart';
import 'package:pure_codes/src/maxicode/maxi_code_geometry.dart';
import 'package:pure_codes/src/maxicode/maxi_code_grid.dart';
import 'package:pure_codes/src/maxicode/maxi_code_result.dart';
import 'package:pure_codes/src/maxicode/maxi_code_text_decoder.dart';
import 'package:pure_codes/src/maxicode/maxi_code_words.dart';
import 'package:pure_codes/src/maxicode/ring_finder.dart';

/// The contrasts for the elements on a line. The first is for noise, and the second is for thin rings with blur.
const _contrasts = [0.3, 0.12];

/// The quantities of blur that the reader removes, one after the other.
const _sharpness = [0.0, 0.5, 1.0];

/// The largest number of times that the scanner tries to read the same rings.
const _maxAttempts = 3;

/// The side of the squares in which the scanner counts the attempts, in pixels.
const _squareSide = 4;

/// The largest number of positions that the scanner examines in one copy of the image. A photo of a monitor has a
/// pattern of thin lines with thousands of them.
const _maxPositions = 3000;

/// The largest number of rings that the scanner tries to read in one copy of the image.
const _maxShapes = 60;

/// Finds the MaxiCodes of one image.
final class MaxiCodeScanner {
  /// The number of attempts in each square of the image.
  final Map<(int, int), int> _attempts = {};

  /// The rings that the scanner tried to read in one copy of the image.
  final List<RingShape> _shapes = [];

  /// The centers of the codes that the scanner read, with the radius of the rings.
  final List<({ImagePoint center, double radius})> _found = [];

  /// Finds the codes one after the other. The scanner looks for the next code only when the caller needs it.
  ///
  /// The scanner uses a smaller copy of the image only if the copy before it has no code. A smaller copy has less noise.
  Iterable<MaxiCodeResult> scan(CodeImage image) sync* {
    for (final (image: copy, :scale) in pyramidOf(MeasuredImage.of(image).gray)) {
      _attempts.clear();
      _shapes.clear();
      var isEmpty = true;
      for (final result in _scanCopy(GrayView(copy), scale: scale)) {
        isEmpty = false;
        yield result;
      }
      if (!isEmpty) return;
    }
  }

  Iterable<MaxiCodeResult> _scanCopy(GrayView gray, {required int scale}) sync* {
    for (final line in scanLinesOf(gray.width, gray.height)) {
      final values = line.read(gray);
      for (final contrast in _contrasts) {
        final centers = findRingCenters(line, .find(values, contrast: contrast)).toList();
        for (final (:point, :module) in centers) {
          if (_readAt(point, gray, module: module, scale: scale) case final result?) yield result;
        }
        if (centers.isNotEmpty) break;
      }
    }
  }

  MaxiCodeResult? _readAt(ImagePoint point, GrayView gray, {required double module, required int scale}) {
    if (_found.any((code) => distanceBetween(code.center, point) < code.radius)) return null;
    final square = (point.x ~/ _squareSide, point.y ~/ _squareSide);
    final attempts = _attempts[square] ?? 0;
    if (attempts >= _maxAttempts || _attempts.length >= _maxPositions) return null;
    _attempts[square] = attempts + 1;
    final shape = _shapes.length < _maxShapes ? measureRings(gray, point, module: module) : null;
    if (shape == null) return null;
    _shapes.add(shape);
    // The other lines through these rings also give this center.
    _attempts[square] = _maxAttempts;
    final result = _readShape(shape, gray, scale: scale);
    if (result != null) _found.add((center: shape.center, radius: shape.module * kMaxiRings.last));
    return result;
  }
}

MaxiCodeResult? _readShape(RingShape shape, GrayView gray, {required int scale}) {
  for (final grid in gridsOf(shape, gray)) {
    for (final sharpness in _sharpness) {
      final data = repairMaxiWords(maxiWordsOn(grid, gray, sharpness: sharpness));
      final result = data == null ? null : _resultOf(data, grid, scale: scale);
      if (result != null) return result;
    }
  }
  return null;
}

MaxiCodeResult? _resultOf(MaxiData data, ModuleMap grid, {required int scale}) {
  final (:mode, :words, :repairedWords) = data;
  final hasCarrier = mode < 4;
  final carrier = hasCarrier ? carrierOf(words, hasLetters: mode == 3) : null;
  final text = maxiTextOf(words.sublist(hasCarrier ? kMaxiInnerWords : 1));
  if (text == null || (hasCarrier && carrier == null) || (text.isEmpty && carrier == null)) return null;
  final (top, bottom) = (-kMaxiTop / kMaxiRowPitch, (kMaxiHeight - kMaxiTop) / kMaxiRowPitch);
  return MaxiCodeResult(
    text: text,
    corners: [
      for (final (x, y) in [(0.0, top), (kMaxiWidth, top), (kMaxiWidth, bottom), (0.0, bottom)])
        if (grid.pointAt(x, y) case final point) (x: point.x * scale, y: point.y * scale),
    ],
    mode: mode,
    carrier: carrier,
    repairedWords: repairedWords,
  );
}
