import 'package:pure_codes/src/barcode/line_elements.dart';

/// The limits of the width of a wide element, in comparison with a thin one.
const _minRatio = 1.6;
const _maxRatio = 3.8;

/// The largest difference of a character. The unit is the square of the difference between a wide and a thin element.
///
/// Two characters are different in two elements or more, so the middle between them has the distance 0.5.
const _maxCost = 0.5;

/// The largest part by which the size of a character differs from the size of the character before it.
const _maxGrowth = 0.25;

/// Compares the elements of a line with characters that have only thin and wide elements.
///
/// The ink makes the bars wider and the spaces thinner, so the two kinds have their own widths. The matcher measures them
/// in a character that it knows.
final class TwoWidthMatcher {
  TwoWidthMatcher._(this._elements, this._bars, this._spaces);

  final LineElements _elements;

  /// The widths of a thin and of a wide bar.
  final ({double thin, double wide}) _bars;

  /// The widths of a thin and of a wide space.
  final ({double thin, double wide}) _spaces;

  /// Returns the matcher for a code that starts with the character [pattern] at the element [first].
  ///
  /// The pattern must have a wide bar and a wide space. Returns `null` if the elements are not this character.
  static TwoWidthMatcher? of(LineElements elements, int first, List<bool> pattern) {
    if (!_canBe(pattern, elements, first)) return null;
    double averageOf({required bool isBar, required bool isWide}) {
      final widths = [
        for (var i = isBar ? 0 : 1; i < pattern.length; i += 2)
          if (pattern[i] == isWide) elements.widthOf(first + i),
      ];
      return widths.fold(0.0, (sum, width) => sum + width) / widths.length;
    }

    final bars = (thin: averageOf(isBar: true, isWide: false), wide: averageOf(isBar: true, isWide: true));
    final spaces = (thin: averageOf(isBar: false, isWide: false), wide: averageOf(isBar: false, isWide: true));
    final ratio = (bars.wide + spaces.wide) / (bars.thin + spaces.thin);
    if (ratio < _minRatio || ratio > _maxRatio || bars.wide <= bars.thin || spaces.wide <= spaces.thin) return null;
    final matcher = TwoWidthMatcher._(elements, bars, spaces);
    return matcher._costOf(pattern, first).cost <= _maxCost ? matcher : null;
  }

  /// Returns `false` if a thin element is wider than a wide element of the same color. This test is fast.
  static bool _canBe(List<bool> pattern, LineElements elements, int first) {
    for (var i = 0; i + 2 < pattern.length; i++) {
      if (pattern[i] == pattern[i + 2]) continue;
      if (elements.widthOf(first + i) > elements.widthOf(first + i + 2) != pattern[i]) return false;
    }
    return true;
  }

  /// The width of a thin element with no ink.
  double get module => (_bars.thin + _spaces.thin) / 2;

  /// The widths of the elements of [pattern], and their sum.
  ({List<double> widths, double sum}) _expected(List<bool> pattern) {
    final widths = [
      for (final (i, isWide) in pattern.indexed)
        if (i.isEven) isWide ? _bars.wide : _bars.thin else isWide ? _spaces.wide : _spaces.thin,
    ];
    return (widths: widths, sum: widths.fold(0, (sum, width) => sum + width));
  }

  /// Returns the difference between [pattern] and the elements from [first], and the size of these elements.
  ({double cost, double scale}) _costOf(List<bool> pattern, int first) {
    final (:widths, :sum) = _expected(pattern);
    final scale = _elements.spanOf(first, pattern.length) / sum;
    final unit = (_bars.wide + _spaces.wide - _bars.thin - _spaces.thin) / 2;
    var cost = 0.0;
    for (final (i, width) in widths.indexed) {
      final difference = (_elements.widthOf(first + i) / scale - width) / unit;
      cost += difference * difference;
    }
    return (cost: cost, scale: scale);
  }

  /// Returns the position in [patterns] of the character at the element [first], or `null` if there is none.
  ///
  /// The [scale] is the size of the character before it. The result has the size of this character.
  ({int index, double scale})? match(List<List<bool>> patterns, int first, {required double scale}) {
    ({int index, double scale, double cost})? best;
    for (final (i, pattern) in patterns.indexed) {
      final (:cost, scale: own) = _costOf(pattern, first);
      if (cost < (best?.cost ?? _maxCost)) best = (index: i, scale: own, cost: cost);
    }
    if (best == null || (best.scale / scale - 1).abs() > _maxGrowth) return null;
    return (index: best.index, scale: best.scale);
  }
}
