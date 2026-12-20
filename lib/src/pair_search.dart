import 'package:pure_qr/src/image_point.dart';
import 'package:pure_qr/src/pattern.dart';

/// The smallest number of rows of the image in which the scanner must see a pattern.
const _minCount = 2;

/// The largest difference between the module sizes of the two patterns, as a factor.
const _maxSizeRatio = 1.35;

/// The limits for the distance between the two patterns, in modules.
const _minModules = 5.0;
const _maxModules = 400.0;

/// The number of nearest patterns that the search combines with each pattern.
const _maxNeighbors = 4;

/// Three patterns, but the pattern with the index `missing` is only a guess.
///
/// The index is for the points top left, top right, bottom right and bottom left. Thus it is 0, 1 or 3.
typedef PartialTrio = ({FinderPoints points, int missing});

/// Returns the codes that two of the [patterns] can be a part of. This is for codes with a finder pattern that is dirty,
/// covered or not in the image.
///
/// The function asks [isFree] again before each pair. Thus it does not use the patterns of a code that the caller found.
Iterable<PartialTrio> searchPairs(List<Pattern> patterns, {required bool Function(Pattern pattern) isFree}) sync* {
  final clear = [
    for (final pattern in patterns)
      if (pattern.count >= _minCount && isFree(pattern)) pattern,
  ];
  for (final first in clear) {
    for (final second in _nearest(first, clear)) {
      if (isFree(first) && isFree(second)) yield* _trioOptions(first, second);
    }
  }
}

Iterable<Pattern> _nearest(Pattern first, List<Pattern> patterns) {
  double distanceTo(Pattern other) => distanceBetween(centerOf(first), centerOf(other));
  final similar = patterns.where((other) => _isSimilar(first, other, distance: distanceTo(other))).toList()
    ..sort((a, b) => distanceTo(a).compareTo(distanceTo(b)));
  return similar.take(_maxNeighbors);
}

bool _isSimilar(Pattern first, Pattern second, {required double distance}) {
  final ratio = first.moduleSize / second.moduleSize;
  final modules = 2 * distance / (first.moduleSize + second.moduleSize);
  return ratio <= _maxSizeRatio && ratio >= 1 / _maxSizeRatio && modules >= _minModules && modules <= _maxModules;
}

/// Returns the codes on one side of the line from [first] to [second]. The search also gives the pair in the opposite
/// order, so it finds the codes on the other side.
Iterable<PartialTrio> _trioOptions(Pattern first, Pattern second) sync* {
  final (x, y) = (second.x - first.x, second.y - first.y);
  Pattern guess(double x, double y) => .new(x: x, y: y, moduleSize: (first.moduleSize + second.moduleSize) / 2);

  yield (points: (first, second, guess(first.x - y, first.y + x)), missing: 3);
  yield (points: (first, guess(first.x + y, first.y - x), second), missing: 1);
  // The two patterns are on the diagonal of the code.
  yield (points: (guess(first.x + (x - y) / 2, first.y + (y + x) / 2), first, second), missing: 0);
}
