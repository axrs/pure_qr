import 'dart:math' as math;
import 'dart:typed_data';

/// The smallest difference between a bar and a space, from 0 to 255.
const _minContrast = 12.0;

/// The bars and the spaces on a line. The elements with an even position are spaces, and the others are bars.
final class LineElements {
  /// Creates the elements between the [edges], which are positions on the line.
  const LineElements(this.edges);

  /// Finds the edges between the bars and the spaces in the [values] of the brightness.
  ///
  /// An edge is in the middle of the brightness between a dark and a light extreme. Thus blur, which makes the thin
  /// elements gray, almost does not move the edges. The [contrast] is the smallest difference between two extremes, as
  /// a part of the full [range] of the line, which is that of [rangeOf].
  factory LineElements.find(Float64List values, {required double contrast, double? range}) {
    final extremes = _extremesOf(values, math.max(_minContrast, (range ?? rangeOf(values)) * contrast));
    return .new(
      .fromList([
        0,
        for (var i = 1; i < extremes.length; i++) _crossing(values, extremes[i - 1], extremes[i]),
        values.length.toDouble(),
      ]),
    );
  }

  /// The start of each element, and then the end of the last element.
  final Float64List edges;

  /// The number of elements.
  int get length => edges.length - 1;

  /// Returns the width of the element [i] in pixels.
  double widthOf(int i) => edges[i + 1] - edges[i];

  /// Returns the width of [count] elements from [first].
  double spanOf(int first, int count) => edges[first + count] - edges[first];

  /// Returns the same elements from the other end of the line, or `null` if a bar is at that end.
  LineElements get reversed {
    final end = edges.last;
    // A bar at the end of the line gets a space with no width, so that the first element is a space.
    return .new(.fromList([if (length.isEven) 0, for (final edge in edges.reversed) end - edge]));
  }
}

/// Returns the difference between the largest and the smallest of the [values].
double rangeOf(Float64List values) {
  // This loop is much faster than `reduce`, and it runs for each pixel of each line.
  var (min, max) = (values[0], values[0]);
  for (var i = 1; i < values.length; i++) {
    final value = values[i];
    if (value < min) min = value;
    if (value > max) max = value;
  }
  return max - min;
}

/// Returns the positions of the extremes of [values]: light, dark, light, and so on.
///
/// The difference between two extremes is [contrast] or more. If the line starts with a bar, the position of the first
/// light extreme is the start of the line.
List<int> _extremesOf(Float64List values, double contrast) {
  final change = _firstChange(values, contrast);
  if (change == null) return [];
  var isLight = values[change.to] > values[change.from];
  final extremes = [if (isLight) 0, change.from];
  for (var start = change.to; start < values.length; isLight = !isLight) {
    final (:at, :end) = isLight ? _lightFrom(start, values, contrast) : _darkFrom(start, values, contrast);
    extremes.add(at);
    start = end;
  }
  return extremes;
}

/// Returns the first two positions with a difference of [contrast] or more, or `null` if there are none.
({int from, int to})? _firstChange(Float64List values, double contrast) {
  var (lowest, highest, min, max) = (0, 0, values[0], values[0]);
  for (var i = 1; i < values.length; i++) {
    final value = values[i];
    if (value < min) (lowest, min) = (i, value);
    if (value > max) (highest, max) = (i, value);
    if (max - min >= contrast) return (from: math.min(lowest, highest), to: i);
  }
  return null;
}

/// Returns the lightest position from [start], and the first position after it that is darker by [contrast].
///
/// A light extreme and a dark extreme come one after the other. Two functions are faster than one with a condition.
({int at, int end}) _lightFrom(int start, Float64List values, double contrast) {
  var (at, extreme, end) = (start, values[start], start + 1);
  for (; end < values.length && values[end] > extreme - contrast; end++) {
    if (values[end] > extreme) (at, extreme) = (end, values[end]);
  }
  return (at: at, end: end);
}

/// Does the same as [_lightFrom] for the darkest position.
({int at, int end}) _darkFrom(int start, Float64List values, double contrast) {
  var (at, extreme, end) = (start, values[start], start + 1);
  for (; end < values.length && values[end] < extreme + contrast; end++) {
    if (values[end] < extreme) (at, extreme) = (end, values[end]);
  }
  return (at: at, end: end);
}

/// Returns the position between the extremes [a] and [b] where the brightness is halfway.
double _crossing(Float64List values, int a, int b) {
  final middle = (values[a] + values[b]) / 2;
  final isFalling = values[a] > values[b];
  for (var i = a + 1; i <= b; i++) {
    if (isFalling ? values[i] > middle : values[i] < middle) continue;
    final (before, after) = (values[i - 1], values[i]);
    return i - 0.5 + (before == after ? 0 : (before - middle) / (before - after));
  }
  return (a + b) / 2 + 0.5;
}
