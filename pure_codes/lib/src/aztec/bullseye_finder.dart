import 'package:pure_codes/src/core/bitmap.dart';

/// A possible center of an Aztec code, on one row of the image.
///
/// The `ring` is a position in the fourth square from the center, and `innerRing` is a position in the third square.
typedef Bullseye = ({int x, int y, int ring, int innerRing, double moduleSide, bool isInverted});

/// The lengths of the lines of a row through the center, in modules. The finder compares 7 modules.
///
/// If the image is not sharp, the module in the middle can have the color of the modules around it.
const _shapes = [
  [1, 1, 1, 1, 1, 1, 1],
  [1, 1, 3, 1, 1],
];

/// The number of modules of a shape.
const _shapeWidth = 7;

/// The limits of the length of a line, in modules.
const _minRun = 0.45;
const _maxRun = 1.7;

/// The smallest side of a module, in pixels.
const _minModuleSide = 1.2;

/// The largest distance between two rows or columns of one center, in modules.
const _maxDistance = 1.5;

/// Returns the positions of [bitmap] with the center of an Aztec code: squares in squares, with the same distances.
///
/// The lines through the center have the same length on each side, in each direction. The function gives one position
/// for each center, with the center that is on most rows first.
List<Bullseye> findBullseyes(Bitmap bitmap) {
  final groups = <List<Bullseye>>[];
  // A screen in a photo can give thousands of centers. Compare a center only with those on the rows near it.
  var near = <List<Bullseye>>[];
  for (var y = 0; y < bitmap.height; y++) {
    near = [
      for (final group in near)
        if (y - group.last.y <= _maxDistance * group.last.moduleSide) group,
    ];
    for (final found in _bullseyesOn(bitmap, y)) {
      final known = near.where((group) => _isSame(group.last, found)).firstOrNull;
      final group = known ?? <Bullseye>[];
      group.add(found);
      if (known != null) continue;
      groups.add(group);
      near.add(group);
    }
  }
  groups.sort((a, b) => b.length.compareTo(a.length));
  return [for (final group in groups) group[group.length ~/ 2]];
}

bool _isSame(Bullseye a, Bullseye b) {
  final distance = _maxDistance * a.moduleSide;
  return a.isInverted == b.isInverted && b.y - a.y <= distance && (a.x - b.x).abs() <= distance;
}

Iterable<Bullseye> _bullseyesOn(Bitmap bitmap, int y) sync* {
  final starts = _runStartsOf(bitmap, y);
  final firstIsDark = bitmap.get(x: 0, y: y);
  // The first run and the last run of the row are not complete.
  for (var i = 1; i < starts.length - 1; i++) {
    for (final shape in _shapes) {
      if (i + shape.length >= starts.length) continue;
      // This test is fast, and it refuses most of the runs.
      if (!_hasShape(shape, starts, first: i)) continue;
      final lines = starts.sublist(i, i + shape.length + 1);
      // The fourth square is light in a normal code.
      if (_bullseyeOf(lines, bitmap, y, shape: shape, isInverted: firstIsDark == i.isEven) case final found?) {
        yield found;
      }
    }
  }
}

/// Returns the center whose lines on the row [y] start at [starts], or `null` if they do not have the [shape].
Bullseye? _bullseyeOf(List<int> starts, Bitmap bitmap, int y, {required List<int> shape, required bool isInverted}) {
  final side = (starts.last - starts.first) / _shapeWidth;
  if (side < _minModuleSide) return null;
  int middleOf(int run) => (starts[run] + starts[run + 1]) ~/ 2;
  final (count, x) = (shape.length, middleOf(shape.length ~/ 2));
  if (!_directions.every((step) => _hasShapeAlong(step, bitmap, (x, y), shape: shape, side: side))) return null;
  return (
    x: x,
    y: y,
    ring: middleOf(count - 1),
    innerRing: middleOf(count - 2),
    moduleSide: side,
    isInverted: isInverted,
  );
}

/// Returns `true` if the lines from the line [first] have the lengths of [shape].
bool _hasShape(List<int> shape, List<int> starts, {int first = 0}) {
  final side = (starts[first + shape.length] - starts[first]) / _shapeWidth;
  for (var i = 0; i < shape.length; i++) {
    final difference = starts[first + i + 1] - starts[first + i] - shape[i] * side;
    if (difference < (_minRun - 1) * side || difference > (_maxRun - 1) * side) return false;
  }
  return true;
}

/// The column and the two diagonals through a center.
const _directions = [(0, 1), (1, 1), (-1, 1)];

/// Returns `true` if the lines of a center are in a [direction] through the pixel [center].
///
/// The camera can see the code from the side, so the lines can have another length than the length [side] on the row.
bool _hasShapeAlong(
  (int, int) direction,
  Bitmap bitmap,
  (int, int) center, {
  required List<int> shape,
  required double side,
}) {
  final limits = (count: shape.length ~/ 2 + 1, distance: (3 * side * _shapeWidth).ceil());
  final (dx, dy) = direction;
  final before = _changesFrom(bitmap, center, step: (-dx, -dy), limits: limits);
  final after = _changesFrom(bitmap, center, step: direction, limits: limits);
  if (before == null || after == null) return false;
  final starts = [for (final distance in before.reversed) 1 - distance, ...after];
  final own = (starts.last - starts.first) / _shapeWidth;
  return own * 3 > side && _hasShape(shape, starts);
}

/// Returns the distances to the first changes of the color, or `null` if there are fewer than `count` changes.
List<int>? _changesFrom(
  Bitmap bitmap,
  (int, int) start, {
  required (int, int) step,
  required ({int count, int distance}) limits,
}) {
  final changes = <int>[];
  var color = bitmap.get(x: start.$1, y: start.$2);
  for (var distance = 1; distance <= limits.distance; distance++) {
    final (x, y) = (start.$1 + step.$1 * distance, start.$2 + step.$2 * distance);
    if (!bitmap.isInside(x: x, y: y)) return null;
    if (bitmap.get(x: x, y: y) == color) continue;
    color = !color;
    changes.add(distance);
    if (changes.length == limits.count) return changes;
  }
  return null;
}

/// Returns the first pixel of each run of the row [y], and then the width of the image.
List<int> _runStartsOf(Bitmap bitmap, int y) {
  final starts = [0];
  final first = y * bitmap.wordsPerRow;
  var before = bitmap.valueWords[first] & 1;
  for (var i = 0; i < bitmap.wordsPerRow; i++) {
    final word = bitmap.valueWords[first + i];
    var edges = word ^ ((word << 1 & 0xFFFFFFFF) | before);
    if (i == bitmap.wordsPerRow - 1) edges &= bitmap.tailMask;
    before = word >> 31;
    while (edges != 0) {
      final rest = edges & (edges - 1);
      starts.add(i * 32 + (edges ^ rest).bitLength - 1);
      edges = rest;
    }
  }
  return starts..add(bitmap.width);
}
