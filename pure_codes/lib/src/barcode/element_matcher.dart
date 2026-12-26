import 'dart:typed_data';

import 'package:pure_codes/src/barcode/line_elements.dart';

/// Compares the elements of a line with the widths of characters.
final class ElementMatcher {
  /// Creates a matcher for the [elements]. The [gain] is the width that the ink adds to each bar, in modules.
  const ElementMatcher(this.elements, {this.gain = 0});

  /// The bars and the spaces.
  final LineElements elements;

  /// The width that a bar has more than it must have. The spaces have less by the same width.
  final double gain;

  /// Returns the position in [patterns] of the character that is most similar to the elements from [first].
  ///
  /// Each pattern has the same number of [modules]. The cost is the sum of the squares of the differences, in modules.
  /// If [isReversed] is `true`, the patterns start at the last element.
  ///
  /// If each difference is [limit] or more, the cost is [limit] and the index has no meaning. A small limit makes the search
  /// in a long list much faster.
  /// Give a limit that is more than the largest cost that you accept.
  ({int index, double cost}) best(
    List<List<int>> patterns,
    int first, {
    required int modules,
    bool isReversed = false,
    double limit = double.infinity,
  }) {
    final widths = _widthsFrom(first, count: patterns.first.length, modules: modules, isReversed: isReversed);
    var (index, cost) = (0, limit);
    for (var i = 0; i < patterns.length; i++) {
      final other = _compare(widths, patterns[i], limit: cost);
      if (other < cost) (index, cost) = (i, other);
    }
    return (index: index, cost: cost);
  }

  /// Returns how different the elements from [first] are from [pattern], which has a number of [modules].
  double costOf(List<int> pattern, int first, {required int modules, bool isReversed = false}) => _compare(
    _widthsFrom(first, count: pattern.length, modules: modules, isReversed: isReversed),
    pattern,
    limit: double.infinity,
  );

  /// Returns the widths of [count] elements in modules, with no ink gain.
  Float64List _widthsFrom(int first, {required int count, required int modules, required bool isReversed}) {
    final scale = modules / elements.spanOf(first, count);
    final widths = Float64List(count);
    for (var i = 0; i < count; i++) {
      final isBar = (first + i).isOdd;
      widths[isReversed ? count - 1 - i : i] = elements.widthOf(first + i) * scale - (isBar ? gain : -gain);
    }
    return widths;
  }
}

/// Returns the sum of the squares of the differences. The function can stop when the sum is more than [limit].
double _compare(Float64List widths, List<int> pattern, {required double limit}) {
  var cost = 0.0;
  for (var i = 0; i < widths.length && cost < limit; i++) {
    final difference = widths[i] - pattern[i];
    cost += difference * difference;
  }
  return cost;
}
