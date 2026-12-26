import 'package:pure_codes/src/barcode/scan_line.dart';
import 'package:pure_codes/src/core/gray_view.dart';
import 'package:pure_codes/src/core/image_point.dart';
import 'package:pure_codes/src/core/module_map.dart';
import 'package:pure_codes/src/maxicode/maxi_code_carrier.dart';
import 'package:pure_codes/src/maxicode/maxi_code_geometry.dart';
import 'package:pure_codes/src/maxicode/maxi_code_grid.dart';
import 'package:pure_codes/src/maxicode/maxi_code_result.dart';
import 'package:pure_codes/src/maxicode/maxi_code_text_decoder.dart';
import 'package:pure_codes/src/maxicode/maxi_code_words.dart';
import 'package:pure_codes/src/maxicode/ring_finder.dart';
import 'package:pure_codes/src/shared_image.dart';

/// The quantities of blur that the reader removes, one after the other.
const _sharpness = [0.0, 0.5, 1.0];

/// The angle between the lines that the scanner uses, in degrees. Rings look the same from each direction.
const _angleStep = 45;

/// The angles of the short lines through a possible center, in degrees. They can find the center more exactly.
const _shortAngles = [15, 165, 75, 105, 30, 150, 60, 120];

/// The part of a short line at each side of the center, in modules, and the contrast of its elements.
const _shortReach = 8.0;
const _shortContrast = 0.2;

/// The largest number of possible centers for which the scanner uses short lines. An image with more of them has a texture.
const _maxShortCenters = 60;

/// The largest number of times that the scanner tries to read the same rings.
const _maxAttempts = 3;

/// The side of the squares in which the scanner counts the attempts, in pixels.
const _squareSide = 4;

/// The largest number of positions that the scanner examines in one copy of the image. A photo of a monitor has a
/// pattern of thin lines with thousands of them.
const _maxPositions = 3000;

/// The largest number of rings that the scanner tries to read in one copy of the image.
const _maxShapes = 60;

/// The largest number of times that the scanner tries to read rings with almost the same center, and the distance between
/// these centers, in modules.
const _maxSameShapes = 2;
const _sameCenter = 0.5;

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
  Iterable<MaxiCodeResult> scan(SharedImage image) sync* {
    for (final level in image.levels) {
      _attempts.clear();
      _shapes.clear();
      var isEmpty = true;
      for (final result in _scanCopy(level)) {
        isEmpty = false;
        yield result;
      }
      if (!isEmpty) return;
    }
  }

  Iterable<MaxiCodeResult> _scanCopy(ImageLevel level) sync* {
    final ImageLevel(:gray, :scale) = level;
    final centers = <(int, int), RingCenter>{};
    var isEmpty = true;
    for (final center in _centersOn(level)) {
      centers.putIfAbsent(_squareOf(center.point), () => center);
      final result = _readAt(center.point, gray, module: center.module, scale: scale);
      if (result == null) continue;
      isEmpty = false;
      yield result;
    }
    if (isEmpty && centers.length <= _maxShortCenters) yield* _scanShort(centers.values, gray, scale: scale);
  }

  /// Returns the possible centers on the long lines.
  static Iterable<RingCenter> _centersOn(ImageLevel level) sync* {
    for (final scanned in level.lines) {
      if (scanned.line.angle % _angleStep != 0) continue;
      for (final elements in scanned.elements) {
        final centers = findRingCenters(scanned.line, elements).toList();
        yield* centers;
        if (centers.isNotEmpty) break;
      }
    }
  }

  /// Reads the codes with short lines through [centers], because the centers can be not sufficiently exact.
  ///
  /// This is a different step after all the long lines. Thus the short lines do not use the attempts of the long lines.
  Iterable<MaxiCodeResult> _scanShort(Iterable<RingCenter> centers, GrayView gray, {required int scale}) sync* {
    _attempts.clear();
    for (final (:point, :module) in centers) {
      for (final angle in _shortAngles) {
        final line = lineThrough(point, angle: angle, reach: _shortReach * module, size: (gray.width, gray.height));
        if (line == null) continue;
        for (final center in findRingCenters(line, .find(line.read(gray), contrast: _shortContrast))) {
          final result = _readAt(center.point, gray, module: center.module, scale: scale);
          if (result != null) yield result;
        }
      }
    }
  }

  static (int, int) _squareOf(ImagePoint point) => (point.x ~/ _squareSide, point.y ~/ _squareSide);

  MaxiCodeResult? _readAt(ImagePoint point, GrayView gray, {required double module, required int scale}) {
    if (_found.any((code) => distanceBetween(code.center, point) < code.radius)) return null;
    final square = _squareOf(point);
    final attempts = _attempts[square] ?? 0;
    if (attempts >= _maxAttempts || _attempts.length >= _maxPositions) return null;
    _attempts[square] = attempts + 1;
    final shape = _shapes.length < _maxShapes ? measureRings(gray, point, module: module) : null;
    if (shape == null) return null;
    // The same rings with almost the same center give the same result.
    final same = _shapes.where((other) => distanceBetween(other.center, shape.center) < _sameCenter * shape.module);
    if (same.length >= _maxSameShapes) return null;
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
    final modules = MaxiModules.of(grid, gray);
    for (final sharpness in _sharpness) {
      final data = repairMaxiWords(modules.wordsWith(sharpness: sharpness));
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
