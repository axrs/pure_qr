import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/finder_scanner.dart';
import 'package:pure_qr/src/image_point.dart';
import 'package:pure_qr/src/pattern.dart';

// The limits are wide, because a camera that sees a code from the side changes its angles and its lengths. The timing
// patterns and the error correction then reject the trios that are not a code.

/// The largest difference between the height and the width of a finder pattern, as a factor.
const _maxStretch = 4.0;

/// The largest difference between the module sizes of two finder patterns, as a factor.
const _maxSizeRatio = 1.7;

/// The largest difference between the two arms of a trio, as a factor.
const _maxArmRatio = 2.5;

/// The largest cosine of the angle between the two arms. The angle is thus between 41 and 139 degrees.
const _maxCosine = 0.75;

/// The limits for the length of an arm, in modules. A code has from 14 to 170, but a tilted pattern has a wrong size.
const _minArmModules = 5.0;
const _maxArmModules = 400.0;

/// The number of nearest patterns that can be in one code with a corner. The other patterns of a code are near it, so
/// more patterns only make the search slower.
const _maxNeighbors = 12;

/// The line from the top left pattern to another pattern of the code.
typedef _Arm = ({Pattern pattern, double x, double y, double length});

/// Three patterns, and a `cost` that is low for a small trio with two equal arms and a right angle.
typedef _Trio = ({FinderPoints points, double cost});

/// Returns the patterns in [bitmap] that can be a finder pattern.
List<Pattern> findPatterns(Bitmap bitmap) => collectFinderCandidates(bitmap, exhaustive: true, maxStretch: _maxStretch);

/// Returns the trios of [patterns] that can be a code, from the most probable to the least probable.
///
/// The function asks [isFree] again before each trio. Thus it does not use the patterns of a code that the caller found.
Iterable<FinderPoints> searchTrios(List<Pattern> patterns, {required bool Function(Pattern pattern) isFree}) {
  final free = patterns.where(isFree).toList();
  final trios = [for (final corner in free) ..._triosAt(corner, free)]..sort((a, b) => a.cost.compareTo(b.cost));
  return trios
      .map((trio) => trio.points)
      .where((points) => isFree(points.$1) && isFree(points.$2) && isFree(points.$3));
}

/// Returns the trios with [corner] at the top left.
Iterable<_Trio> _triosAt(Pattern corner, List<Pattern> patterns) sync* {
  final arms = [for (final pattern in patterns) ?_armTo(corner, pattern)]..sort((a, b) => a.length.compareTo(b.length));
  final nearest = arms.take(_maxNeighbors).toList();
  for (final (index, short) in nearest.indexed) {
    for (final long in nearest.skip(index + 1)) {
      final trio = _combine(corner, short, long);
      if (trio != null) yield trio;
    }
  }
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
  return (points: (corner, right, down), cost: (short.length + long.length) * (1 + distortion));
}
