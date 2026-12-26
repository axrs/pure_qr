import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/finder_scanner.dart';
import 'package:pure_qr/src/image_point.dart';
import 'package:pure_qr/src/pattern.dart';
import 'package:pure_qr/src/pattern_grid.dart';

// The limits are wide, because a camera that sees a code from the side changes its angles and its lengths. The timing
// patterns and the error correction then reject the trios that are not a code.

/// The largest difference between the height and the width of a finder pattern, as a factor.
const _maxStretch = 4.0;

/// The largest difference between the module sizes of two finder patterns, as a factor.
const _maxSizeRatio = 1.7;

/// The largest difference between the two arms of a trio, as a factor.
const _maxArmRatio = 2.5;

/// The largest cosine of the angle between the two arms. The angle is thus between 37 and 143 degrees.
const _maxCosine = 0.8;

/// The limits for the length of an arm, in modules. A code has from 14 to 170, but a tilted pattern has a wrong size.
const _minArmModules = 5.0;
const _maxArmModules = 400.0;

/// The number of nearest patterns that can be in one code with a corner. The other patterns of a code are near it, so
/// more patterns only make the search slower.
const _maxNeighbors = 12;

/// The longest possible arm, in modules of the corner. The other pattern can have larger modules than the corner.
const _maxReach = _maxArmModules * (1 + _maxSizeRatio) / 2;

/// The largest number of patterns with very small modules, on one row each, in a bitmap that is not noise.
const _maxSmallPatterns = 12;

/// The line from the top left pattern to another pattern of the code.
typedef _Arm = ({Pattern pattern, double x, double y, double length});

/// Three patterns, and a `cost` that is low for a small trio with two equal arms and a right angle.
///
/// This is a class and not a record, because Dart sorts a long list of records approximately 60 times more slowly.
final class _Trio {
  const _Trio(this.points, this.cost);

  final FinderPoints points;
  final double cost;
}

/// Returns the patterns in [bitmap] that can be a finder pattern.
List<Pattern> findPatterns(Bitmap bitmap) => collectFinderCandidates(bitmap, exhaustive: true, maxStretch: _maxStretch);

/// Returns the [patterns] without those that are probably noise.
///
/// A pattern is probably noise if only one row shows it, and if its modules are smaller than [minModuleSize]. A clear code
/// can also have such patterns, but only some of them. Thus the function removes them only if there are many.
List<Pattern> withoutNoise(List<Pattern> patterns, {required double minModuleSize}) {
  bool isReal(Pattern pattern) => pattern.count > 1 || pattern.moduleSize >= minModuleSize;
  final real = patterns.where(isReal).toList();
  return patterns.length - real.length > _maxSmallPatterns ? real : patterns;
}

/// Returns the trios of [patterns] that can be a code, from the most probable to the least probable.
///
/// The function asks [isFree] again before each trio. Thus it does not use the patterns of a code that the caller found.
Iterable<FinderPoints> searchTrios(List<Pattern> patterns, {required bool Function(Pattern pattern) isFree}) {
  final free = patterns.where(isFree).toList();
  final grid = PatternGrid(free);
  final trios = [for (final corner in free) ..._triosAt(corner, grid)]..sort((a, b) => a.cost.compareTo(b.cost));
  return trios
      .map((trio) => trio.points)
      .where((points) => isFree(points.$1) && isFree(points.$2) && isFree(points.$3));
}

/// Returns the trios with [corner] at the top left.
Iterable<_Trio> _triosAt(Pattern corner, PatternGrid grid) sync* {
  final nearest = _nearestArms(corner, grid);
  for (final (index, short) in nearest.indexed) {
    for (final long in nearest.skip(index + 1)) {
      final trio = _combine(corner, short, long);
      if (trio != null) yield trio;
    }
  }
}

/// Returns the arms from [corner] to the nearest patterns, from the shortest to the longest.
///
/// The search stops when no pattern of a later ring of cells can be nearer than the arms that it has.
List<_Arm> _nearestArms(Pattern corner, PatternGrid grid) {
  final arms = <_Arm>[];
  final maxLength = _maxReach * corner.moduleSize;
  for (final (:patterns, :reach) in grid.ringsAround(corner.x, corner.y)) {
    if (reach > maxLength) break;
    final count = arms.length;
    arms.addAll([for (final pattern in patterns) ?_armTo(corner, pattern)]);
    if (arms.length > count) arms.sort((a, b) => a.length.compareTo(b.length));
    if (arms.length >= _maxNeighbors && arms[_maxNeighbors - 1].length <= reach) break;
  }
  return arms.take(_maxNeighbors).toList();
}

_Arm? _armTo(Pattern corner, Pattern other) {
  if (identical(corner, other)) return null;
  final ratio = corner.moduleSize / other.moduleSize;
  if (ratio > _maxSizeRatio || ratio < 1 / _maxSizeRatio) return null;
  final length = distanceBetween(centerOf(corner), centerOf(other));
  final modules = 2 * length / (corner.moduleSize + other.moduleSize);
  if (modules < _minArmModules || modules > _maxArmModules) return null;
  return (pattern: other, x: other.x - corner.x, y: other.y - corner.y, length: length);
}

_Trio? _combine(Pattern corner, _Arm short, _Arm long) {
  if (long.length > short.length * _maxArmRatio) return null;
  final cosine = (short.x * long.x + short.y * long.y) / (short.length * long.length);
  if (cosine.abs() > _maxCosine) return null;
  final isClockwise = short.x * long.y > short.y * long.x;
  final (right, down) = isClockwise ? (short.pattern, long.pattern) : (long.pattern, short.pattern);
  final distortion = cosine.abs() + 1 - short.length / long.length;
  return _Trio((corner, right, down), (short.length + long.length) * (1 + distortion));
}
