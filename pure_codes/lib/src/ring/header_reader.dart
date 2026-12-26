import 'dart:typed_data';

import 'package:pure_codes/src/core/gray_view.dart';
import 'package:pure_codes/src/core/ring_frame.dart';
import 'package:pure_codes/src/ring/module_grid.dart';
import 'package:pure_codes/src/ring/ring_headers.dart';
import 'package:pure_codes/src/ring/ring_layout.dart';

/// A possible reading of the header of a code. The `score` is 1 if each module agrees.
typedef HeaderMatch = ({ModuleGrid grid, int parityLevel, double score});

/// The lowest score of a header. Pseudorandom modules give this score very rarely.
const _minScore = 0.5;

/// The smallest side of a module that the decoder can read, in pixels.
const _minModuleSide = 1.0;

/// The largest number of readings of one frame.
const _maxMatches = 2;

/// The smallest part of the positions next to the header where the two rings must have the correct colors.
const _minRingShare = 0.6;

/// Returns the grids of the sizes for which the [frame] has a dark ring and a light ring, with the clearest rings first.
///
/// The [frame] is the outer edge of a region with the color [isDark]. The region can be the first or the second ring.
/// Most regions are not a ring, so the list is almost always empty or short.
List<ModuleGrid> findRingGrids(RingFrame frame, {required bool isDark, required GrayView gray}) {
  final samplers = [
    for (final inset in const [0, 1])
      for (var size = kMinRingSize; size <= kMaxRingSize; size += kRingSizeStep)
        if (frame.shortSide >= _minModuleSide * size)
          _HeaderSampler(.new(frame: frame, size: size, inset: inset, isInverted: isDark == (inset == 1)), gray),
  ].where((sampler) => sampler.hasRings).toList()..sort((a, b) => b.contrast.compareTo(a.contrast));
  return [for (final sampler in samplers) sampler._grid];
}

/// Compares the modules of each of the [grids] with the headers of its size, and returns the best readings.
List<HeaderMatch> matchHeaders(Iterable<ModuleGrid> grids, GrayView gray) => ([
  for (final grid in grids) ?_matchGrid(grid, gray),
]..sort((a, b) => b.score.compareTo(a.score))).take(_maxMatches).toList();

/// Returns the best header for a [grid], or `null` if no header agrees.
HeaderMatch? _matchGrid(ModuleGrid grid, GrayView gray) {
  final sampler = _HeaderSampler(grid, gray);
  if (!sampler.hasRings) return null;
  final modules = sampler.colors;
  // The largest sum that the modules from each position can give.
  final rest = Float64List(kHeaderLength + 1);
  for (var j = kHeaderLength - 1; j >= 0; j--) {
    rest[j] = rest[j + 1] + modules[j].abs();
  }
  final total = rest.first;
  final (:best, :sum) = _bestHeader(modules, rest, _signsOf(grid.size));
  if (best < 0) return null;
  return (grid: grid.turned(best ~/ kParityLevels), parityLevel: best % kParityLevels, score: sum / total);
}

/// Returns the header that agrees the most with the [modules], or a negative position if no header agrees.
///
/// The function stops the sum of a header when the modules in the [rest] cannot make it sufficient.
({int best, double sum}) _bestHeader(Float32List modules, Float64List rest, Int8List signs) {
  var (best, bestSum) = (-1, _minScore * rest.first);
  for (var i = 0; i < kOrientations * kParityLevels; i++) {
    var sum = 0.0;
    var j = 0;
    while (j < kHeaderLength && sum + rest[j] >= bestSum) {
      for (final end = j + _headerStep; j < end; j++) {
        sum += modules[j] * signs[i * kHeaderLength + j];
      }
    }
    if (j == kHeaderLength && sum >= bestSum) (best, bestSum) = (i, sum);
  }
  return (best: best, sum: bestSum);
}

/// The number of modules of a header that the reader adds between two tests.
const _headerStep = 8;

/// The smallest difference between the brightness of the two rings.
const _minContrast = 4;

/// Reads the brightness of the modules of the header, and of the two rings next to them.
final class _HeaderSampler {
  _HeaderSampler(this._grid, this._gray) : _modules = headerModulesOf(_grid.size);

  final ModuleGrid _grid;
  final GrayView _gray;
  final Int32List _modules;

  /// Returns the brightness at the module [index], or at a distance of [depth] modules to the outside.
  double _read(int index, int depth) {
    final module = _modules[index];
    final (dx, dy) = const [(0, -1), (1, 0), (0, 1), (-1, 0)][index ~/ kHeaderSideLength];
    final (:x, :y) = _grid.pointAt(module % _grid.size + 0.5 + dx * depth, module ~/ _grid.size + 0.5 + dy * depth);
    return _grid.sign * _gray.at(x, y);
  }

  /// `true` if most of the positions have a dark ring and a light ring.
  ///
  /// Most sizes are wrong. A quarter of the positions is sufficient to see this.
  bool get hasRings => _measure(step: 4).hasRings && _rings.hasRings;

  /// The average difference between the brightness of the two rings.
  double get contrast => _rings.contrast;

  /// The color of each module of the header, from -1 (light) to 1 (dark).
  Float32List get colors => .fromList([
    for (var i = 0; i < kHeaderLength; i++) ((_rings.middles[i] - _read(i, 0)) * 2 / contrast).clamp(-1.0, 1.0),
  ]);

  late final _Rings _rings = _measure(step: 1);

  /// Measures the two rings at each [step]th position.
  _Rings _measure({required int step}) {
    final middles = Float32List(kHeaderLength);
    var (correct, sum) = (0, 0.0);
    for (var i = 0; i < kHeaderLength; i += step) {
      // Most sizes are wrong, so stop when the other positions cannot make the rings sufficient.
      if (correct * step + kHeaderLength - i < _minRingShare * kHeaderLength) return _noRings;
      final (dark, light) = (_read(i, 2), _read(i, 1));
      if (light - dark > _minContrast) correct++;
      sum += light - dark;
      middles[i] = (light + dark) / 2;
    }
    final hasRings = correct * step >= _minRingShare * kHeaderLength && sum > 0;
    return (hasRings: hasRings, contrast: sum * step / kHeaderLength, middles: middles);
  }
}

final _Rings _noRings = (hasRings: false, contrast: 0.0, middles: Float32List(0));

/// The two rings near the header. The `middles` are the brightness between dark and light, for each position.
typedef _Rings = ({bool hasRings, double contrast, Float32List middles});

final Map<int, Int8List> _signs = {};

/// Returns 1 or -1 for each module of each header of [size], for each orientation.
Int8List _signsOf(int size) => _signs[size] ??= .fromList([
  for (var orientation = 0; orientation < kOrientations; orientation++)
    for (final header in ringHeadersOf(size))
      for (var i = 0; i < kHeaderLength; i++) header[headerIndexOf(orientation, i)] * 2 - 1,
]);
