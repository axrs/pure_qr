import 'dart:math' as math;

import 'package:pure_qr/src/bent_grid.dart';
import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/decoder_state.dart';
import 'package:pure_qr/src/detector.dart';
import 'package:pure_qr/src/finder_check.dart';
import 'package:pure_qr/src/grid_fitter.dart';
import 'package:pure_qr/src/image_point.dart';
import 'package:pure_qr/src/known_modules.dart';
import 'package:pure_qr/src/module_size.dart';
import 'package:pure_qr/src/pair_search.dart';
import 'package:pure_qr/src/pattern.dart';
import 'package:pure_qr/src/timing_check.dart';
import 'package:pure_qr/src/variants.dart';

/// The largest code that the sampler bends. A larger code has many alignment patterns, which are faster.
const _maxSize = 69;

/// The smallest part of the known modules that must have the correct color.
const _minShare = 0.8;

/// The same after the fitter bent the grid, before it uses all the modules. In the test photos, each code that needs this
/// step had 0.89 or more.
const _minShareForAll = 0.87;

/// The smallest part of the color changes of a timing pattern that must be there.
const _minTiming = 0.8;
const _minPairTiming = 0.85;

/// Samples the code of [trio] on paper that is not flat. The result is empty if [trio] is not a code.
///
/// The samples share the buffer for the modules, so use a sample before the next one.
Iterable<DetectedCode> sampleBentTrio(Variant variant, FinderPoints trio, {DecoderBuffers? buffers}) {
  final bitmap = variant.bitmap;
  final measured = measureTrio(bitmap, trio);
  if (measured == null) return const [];
  final (:size, :moduleSize) = measured;
  final fitters = [
    for (final candidate in _sizesNear(size, steps: 2))
      if (hasFinderCores(bitmap, trio, size: candidate) && timingShare(bitmap, trio, size: candidate) >= _minTiming)
        ?_fitterAt(bitmap, _baseOf(trio, size: candidate, moduleSize: moduleSize)),
  ];
  return _samplesOf(_bestOf(fitters), variant, moduleSize: moduleSize, buffers: buffers);
}

/// Returns a fitter for [base] with its corner in place.
///
/// Returns `null` if the finder patterns do not agree with [base]. The search of the corner is slow, so this check
/// comes first.
GridFitter? _fitterAt(Bitmap bitmap, GridBase base) {
  final fitter = GridFitter(bitmap, base);
  if (fitter.finderShare < kMinFinderCoreShare) return null;
  return fitter..placeCorner();
}

/// Samples the code of [trio], which has a pattern that is only a guess. The result is empty if it is not a code.
///
/// The samples share the buffer for the modules, so use a sample before the next one.
Iterable<DetectedCode> samplePartialTrio(Variant variant, PartialTrio trio, {DecoderBuffers? buffers}) {
  final bitmap = variant.bitmap;
  final (:points, :missing) = trio;
  final measured = _measurePair(bitmap, trio);
  if (measured == null) return const [];
  final (:size, :moduleSize) = measured;
  final fitters = [
    for (final candidate in _sizesNear(size, steps: 1))
      if (missing == 0 || timingShare(bitmap, points, size: candidate) >= _minPairTiming)
        GridFitter(bitmap, _baseOf(points, size: candidate, moduleSize: moduleSize))
          ..placePattern(missing)
          ..placeCorner(),
  ];
  return _samplesOf(_bestOf(fitters), variant, moduleSize: moduleSize, buffers: buffers);
}

/// Measures a code from the two patterns that are not a guess.
({int size, double moduleSize})? _measurePair(Bitmap bitmap, PartialTrio trio) {
  final (topLeft, topRight, bottomLeft) = trio.points;
  final (first, second) = switch (trio.missing) {
    0 => (topRight, bottomLeft),
    1 => (topLeft, bottomLeft),
    _ => (topLeft, topRight),
  };
  final measured = measureModuleSize(bitmap, first, second);
  // A line at 45 degrees through a pattern is longer.
  final moduleSize = trio.missing == 0 ? measured / math.sqrt2 : measured;
  // This is also true if the size is not a number.
  if (!(moduleSize >= 1)) return null;
  final side = distanceBetween(centerOf(topLeft), centerOf(topRight)) / moduleSize + 2 * kFinderCenter;
  return (size: ((side - 17) / 4).round() * 4 + 17, moduleSize: moduleSize);
}

Iterable<int> _sizesNear(int size, {required int steps}) => [
  for (var step = -steps; step <= steps; step++) size + 4 * step,
].where((candidate) => candidate >= 21 && candidate <= _maxSize);

GridBase _baseOf(FinderPoints trio, {required int size, required double moduleSize}) {
  final corner = parallelogramCorner(trio, moduleSize: moduleSize);
  return (
    size: size,
    moduleSize: moduleSize,
    points: [
      for (final pattern in [trio.$1, trio.$2, corner, trio.$3]) centerOf(pattern),
    ],
  );
}

/// Returns the fitter with the most known modules, or `null` if none has sufficient modules.
GridFitter? _bestOf(List<GridFitter> fitters) {
  final options = [for (final fitter in fitters) (fitter: fitter, share: fitter.share)]
    ..sort((a, b) => b.share.compareTo(a.share));
  return options.isEmpty || options.first.share < _minShare ? null : options.first.fitter;
}

/// Samples the code after each step of the [fitter], because more steps are not better for each image.
///
/// The samples from the grayscale image are for a code that is not sharp.
Iterable<DetectedCode> _samplesOf(
  GridFitter? fitter,
  Variant variant, {
  required double moduleSize,
  DecoderBuffers? buffers,
}) sync* {
  if (fitter == null) return;
  final out = buffers?.sampled;
  final (image: gray, scale: grayScale) = variant.gray;
  final scale = variant.scale / grayScale;
  DetectedCode codeOf(Bitmap bits) => (
    bits: bits,
    points: [for (final point in fitter.points) Pattern(x: point.x, y: point.y, moduleSize: moduleSize)],
  );
  yield codeOf(fitter.sample(out: out));
  fitter.fitKnown();
  yield codeOf(fitter.sample(out: out));
  yield codeOf(fitter.sampleGray(gray, scale: scale, out: out));
  // The next step is very slow.
  if (fitter.share < _minShareForAll) return;
  fitter.fitAll();
  yield codeOf(fitter.sample(out: out));
  yield codeOf(fitter.sampleGray(gray, scale: scale, out: out));
}
