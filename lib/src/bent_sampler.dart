import 'dart:math' as math;

import 'package:pure_qr/src/bent_grid.dart';
import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/decoder_state.dart';
import 'package:pure_qr/src/detector.dart';
import 'package:pure_qr/src/grid_fitter.dart';
import 'package:pure_qr/src/image_point.dart';
import 'package:pure_qr/src/module_size.dart';
import 'package:pure_qr/src/pair_search.dart';
import 'package:pure_qr/src/pattern.dart';
import 'package:pure_qr/src/timing_check.dart';

/// The largest code that the sampler bends. A larger code has many alignment patterns, which are faster.
const _maxSize = 69;

/// The smallest part of the known modules that must have the correct color.
const _minShare = 0.8;

/// The smallest part of the color changes of a timing pattern that must be there.
const _minTiming = 0.8;
const _minPairTiming = 0.85;

/// Samples the code of [trio] on paper that is not flat. The result is empty if [trio] is not a code.
///
/// The samples share the buffer for the modules, so use a sample before the next one.
Iterable<DetectedCode> sampleBentTrio(Bitmap bitmap, FinderPoints trio, {DecoderBuffers? buffers}) {
  final measured = measureTrio(bitmap, trio);
  if (measured == null) return const [];
  final (:size, :moduleSize) = measured;
  final fitters = [
    for (final candidate in _sizesNear(size, steps: 2))
      if (timingShare(bitmap, trio, size: candidate) >= _minTiming)
        GridFitter(bitmap, _baseOf(trio, size: candidate, moduleSize: moduleSize))..placeCorner(),
  ];
  return _samplesOf(_bestOf(fitters), moduleSize: moduleSize, buffers: buffers);
}

/// Samples the code of [trio], which has a pattern that is only a guess. The result is empty if it is not a code.
///
/// The samples share the buffer for the modules, so use a sample before the next one.
Iterable<DetectedCode> samplePartialTrio(Bitmap bitmap, PartialTrio trio, {DecoderBuffers? buffers}) {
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
  return _samplesOf(_bestOf(fitters), moduleSize: moduleSize, buffers: buffers);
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
Iterable<DetectedCode> _samplesOf(GridFitter? fitter, {required double moduleSize, DecoderBuffers? buffers}) sync* {
  if (fitter == null) return;
  DetectedCode sample() => (
    bits: fitter.sample(out: buffers?.sampled),
    points: [for (final point in fitter.points) Pattern(x: point.x, y: point.y, moduleSize: moduleSize)],
  );
  yield sample();
  fitter.fitKnown();
  yield sample();
  fitter.fitAll();
  yield sample();
}
