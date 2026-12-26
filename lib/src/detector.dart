import 'dart:math' as math;

import 'package:pure_qr/src/alignment.dart';
import 'package:pure_qr/src/alignment_grid.dart';
import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/corner_estimator.dart';
import 'package:pure_qr/src/debug.dart';
import 'package:pure_qr/src/decoder_state.dart';
import 'package:pure_qr/src/finder.dart';
import 'package:pure_qr/src/finder_check.dart';
import 'package:pure_qr/src/format_info.dart';
import 'package:pure_qr/src/image_point.dart';
import 'package:pure_qr/src/info.dart';
import 'package:pure_qr/src/known_modules.dart';
import 'package:pure_qr/src/module_size.dart';
import 'package:pure_qr/src/pattern.dart';
import 'package:pure_qr/src/perspective.dart';
import 'package:pure_qr/src/timing_check.dart';

/// The modules of a code, and its patterns in the image: top left, top right, bottom right, bottom left.
typedef DetectedCode = ({Bitmap bits, List<Pattern> points});

/// The distance from the edge of a code to the center of a finder pattern, in modules.
const kFinderCenter = 3.5;

/// The distance from the edge of a code to the center of the last alignment pattern, in modules.
const _alignmentCenter = 6.5;

/// The search areas for the alignment pattern, in modules. The small area is fast and has few false patterns.
const _alignmentAllowances = [4.0, 8.0, 16.0];

/// Finds codes in a black and white image.
class Detector {
  /// Detects one code in [bitmap].
  ///
  /// The search also finds a light code on a dark background. The parameter [strict] is for `findFinder`.
  ///
  /// Returns `null` if there is no code.
  static DetectedCode? detect(Bitmap bitmap, {bool strict = true, QrDecoderState? state}) {
    final buffers = buffersOf(state);
    final trio = _findTrio(bitmap, strict: strict, buffers: buffers);
    if (trio != null) return detectTrio(bm: bitmap, trio: trio, buffers: buffers);
    // The image has no dark finder patterns on a light background.
    final negated = bitmap.negated();
    final negatedTrio = _findTrio(negated, strict: strict, buffers: buffers);
    return negatedTrio == null ? null : detectTrio(bm: negated, trio: negatedTrio, buffers: buffers);
  }

  /// Returns the trio of the fast search. The fast search can miss a small code in a large image, so then the function
  /// does an exhaustive search.
  static FinderPoints? _findTrio(Bitmap bitmap, {required bool strict, required DecoderBuffers buffers}) =>
      findFinder(bitmap, strict: strict, buffers: buffers) ??
      findFinder(bitmap, exhaustive: true, strict: strict, buffers: buffers);

  /// Reads the modules of the code with the finder patterns [trio].
  ///
  /// Returns `null` if the size of the modules or the size of the code is not possible.
  static DetectedCode? detectTrio({required Bitmap bm, required FinderPoints trio, DecoderBuffers? buffers}) {
    final (topLeft, topRight, bottomLeft) = trio;
    final moduleSize = (measureModuleSize(bm, topLeft, topRight) + measureModuleSize(bm, topLeft, bottomLeft)) / 2.0;
    // This is also true if the size is not a number.
    if (!(moduleSize >= 1.0)) return null;
    final size = _estimateSize(trio, moduleSize: moduleSize);
    if (size == null) return null;
    qrLog(() => 'Detector.detect: moduleSize=$moduleSize, size=$size');

    final corner = _findCorner(bm, trio, size: size, moduleSize: moduleSize);
    return _sample(bm, trio, corner, size: size, buffers: buffers);
  }
}

/// The smallest size for which the decoder also tries the next sizes. The error of the measurement increases with the size.
const _firstUncertainSize = 33;

/// The largest estimate of the version. It can be too large for a code of the version 40.
const _maxEstimate = 43.5;

/// The smallest size of a code with more than one alignment pattern.
const _firstGridSize = 45;

/// The smallest size for which the decoder checks the finder patterns first. Noise looks like a large code. In a photo from
/// very near, the patterns of a small code can be too bent for this check.
const _firstCheckedSize = 45;

/// The smallest part of the color changes of a timing pattern that must be there. Random modules have about a half.
const _minTimingShare = 0.5;

/// The fourth point of a code: its position in the image, and its distance from the left edge and the top edge in modules.
typedef _Corner = ({Pattern pattern, double module});

/// Samples the code of [trio] in different ways, from the most probable to the least probable.
///
/// The result is empty if [trio] is not a code. It shares the buffer for the modules, so use a sample before the next one.
Iterable<DetectedCode> sampleTrio(Bitmap bitmap, FinderPoints trio, {DecoderBuffers? buffers}) sync* {
  final measured = measureTrio(bitmap, trio);
  if (measured == null) return;
  final (:size, :moduleSize) = measured;
  if (size >= _firstCheckedSize && !hasFinderCores(bitmap, trio, size: size)) return;
  if (timingShare(bitmap, trio, size: size) < _minTimingShare) return;
  final edges = estimateCorner(bitmap, trio, size: size);
  for (final candidate in _sizesNear(size)) {
    final corners = [
      _findCorner(bitmap, trio, size: candidate, moduleSize: moduleSize),
      if (edges != null)
        (pattern: Pattern(x: edges.x, y: edges.y, moduleSize: moduleSize), module: candidate.toDouble()),
    ];
    for (final corner in corners) {
      yield* _samplesAt(bitmap, trio, corner, size: candidate, buffers: buffers);
    }
  }
}

/// Samples the code of [trio] with the fourth point [corner]. The result is empty if the sample cannot be read.
Iterable<DetectedCode> _samplesAt(
  Bitmap bitmap,
  FinderPoints trio,
  _Corner corner, {
  required int size,
  DecoderBuffers? buffers,
}) sync* {
  // A sample with no correct format information cannot be read. Most trios are not a code, so check this first.
  if (!_hasCodeInfo(bitmap, trio, corner, size: size, buffers: buffers)) return;
  final quick = _sample(bitmap, trio, corner, size: size, buffers: buffers);
  // The search for the other alignment patterns is slow. Random modules often have correct information, so also look
  // at the finder patterns first.
  final hasGrid = size >= _firstGridSize && finderCoreShare(quick.bits) >= kMinFinderCoreShare;
  yield quick;
  if (hasGrid) yield _sampleGrid(bitmap, trio, corner, size: size, buffers: buffers);
}

/// Returns the size of a code and the size of its modules, or `null` if [trio] is not a code.
///
/// The function measures the two arms separately, because a module can have a different width and height in the image.
({int size, double moduleSize})? measureTrio(Bitmap bitmap, FinderPoints trio) {
  final (topLeft, topRight, bottomLeft) = trio;
  final width = measureModuleSize(bitmap, topLeft, topRight);
  final height = measureModuleSize(bitmap, topLeft, bottomLeft);
  final columns = distanceBetween(centerOf(topLeft), centerOf(topRight)) / width;
  final rows = distanceBetween(centerOf(topLeft), centerOf(bottomLeft)) / height;
  // This is also false if one of the values is not a number.
  if (!(width + height >= 2 && columns <= 2 * rows && rows <= 2 * columns)) return null;
  final version = ((columns + rows) / 2 + 2 * kFinderCenter - 17) / 4;
  if (version < 0.5 || version >= _maxEstimate) return null;
  return (size: math.min(40, version.round()) * 4 + 17, moduleSize: (width + height) / 2);
}

Iterable<int> _sizesNear(int size) =>
    size < _firstUncertainSize ? [size] : [size, size - 4, size + 4].where((candidate) => candidate <= 177);

/// Returns the alignment pattern near the bottom right corner. If there is none, returns the fourth corner of a
/// parallelogram.
_Corner _findCorner(Bitmap bitmap, FinderPoints trio, {required int size, required double moduleSize}) {
  final alignment = _tryFindAlignment(bitmap, trio, size: size, moduleSize: moduleSize);
  return alignment == null
      ? (pattern: parallelogramCorner(trio, moduleSize: moduleSize), module: size - kFinderCenter)
      : (pattern: alignment, module: size - _alignmentCenter);
}

/// Returns `true` if the sample of [trio] and [corner] has correct format information and the version of its size.
///
/// The function reads only the modules of this information. Thus it is much faster than [_sample].
bool _hasCodeInfo(Bitmap bitmap, FinderPoints trio, _Corner corner, {required int size, DecoderBuffers? buffers}) {
  final (:from, :to) = _matchedPoints(trio, corner, size: size);
  return hasCodeInfo(sampleCodeInfo(bitmap, size: size, from: from, to: to, out: buffers?.sampled));
}

DetectedCode _sample(Bitmap bitmap, FinderPoints trio, _Corner corner, {required int size, DecoderBuffers? buffers}) {
  final (:from, :to) = _matchedPoints(trio, corner, size: size);
  final bits = sampleCode(bitmap, size: size, from: from, to: to, out: buffers?.sampled);
  return (bits: bits, points: _pointsOf(trio, corner));
}

/// Samples a code with many alignment patterns. The fourth point [corner] is only for the first estimate.
DetectedCode _sampleGrid(
  Bitmap bitmap,
  FinderPoints trio,
  _Corner corner, {
  required int size,
  DecoderBuffers? buffers,
}) {
  final (:from, :to) = _matchedPoints(trio, corner, size: size);
  final grid = findAlignmentGrid(
    bitmap,
    perspectiveOf(from: from, to: to),
    size: size,
  );
  return (bits: sampleGrid(bitmap, grid, size: size, out: buffers?.sampled), points: _pointsOf(trio, corner));
}

List<Pattern> _pointsOf(FinderPoints trio, _Corner corner) => [trio.$1, trio.$2, corner.pattern, trio.$3];

/// Returns four points of the image, and the same points in a code of [size] modules.
({List<ImagePoint> from, List<ImagePoint> to}) _matchedPoints(FinderPoints trio, _Corner corner, {required int size}) {
  final far = size - kFinderCenter;
  return (
    from: [for (final point in _pointsOf(trio, corner)) centerOf(point)],
    to: [
      (x: kFinderCenter, y: kFinderCenter),
      (x: far, y: kFinderCenter),
      (x: corner.module, y: corner.module),
      (x: kFinderCenter, y: far),
    ],
  );
}

/// Returns the number of modules on a side, which is always `4 * n + 1`. Returns `null` if no version has this size.
int? _estimateSize(FinderPoints trio, {required double moduleSize}) {
  final (topLeft, topRight, bottomLeft) = trio;
  int modulesTo(Pattern other) => (distanceBetween(centerOf(topLeft), centerOf(other)) / moduleSize + 0.5).toInt();

  final estimate = (modulesTo(topRight) + modulesTo(bottomLeft)) ~/ 2 + 7;
  final size = estimate + const [1, 0, -1, -2][estimate % 4];
  final version = (size - 17) ~/ 4;
  return version < 1 || version > 40 ? null : size;
}

/// Returns the position that makes a parallelogram with the finder patterns.
Pattern parallelogramCorner(FinderPoints trio, {required double moduleSize}) {
  final (topLeft, topRight, bottomLeft) = trio;
  return Pattern(
    x: topRight.x - topLeft.x + bottomLeft.x,
    y: topRight.y - topLeft.y + bottomLeft.y,
    moduleSize: moduleSize,
  );
}

/// Returns the alignment pattern nearest to the bottom right corner, or `null` if there is none.
Pattern? _tryFindAlignment(Bitmap bitmap, FinderPoints trio, {required int size, required double moduleSize}) {
  if (QrInfo.alignmentPatterns(version: (size - 17) ~/ 4).isEmpty) return null;
  final topLeft = trio.$1;
  final corner = parallelogramCorner(trio, moduleSize: moduleSize);
  final scale = 1.0 - 3.0 / (size - 7);
  final estimate = Pattern(
    x: topLeft.x + scale * (corner.x - topLeft.x),
    y: topLeft.y + scale * (corner.y - topLeft.y),
    moduleSize: moduleSize,
  );
  // If the small area has no pattern, try the next, larger area. The code can also be read without the pattern.
  for (final allowance in _alignmentAllowances) {
    final found = findAlignment(bm: bitmap, est: estimate, allowanceFactor: allowance);
    if (found != null) return found;
  }
  return null;
}
