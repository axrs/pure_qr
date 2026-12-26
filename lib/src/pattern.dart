/// Finder and alignment points returned by the detector.
typedef FinderPoints = (Pattern tl, Pattern tr, Pattern bl);

/// Represents a detected pattern (Finder or Alignment).
class Pattern {
  /// Creates a pattern centered at ([x], [y]) with the given [moduleSize].
  const Pattern({
    required this.x,
    required this.y,
    required this.moduleSize,
    this.count = 1,
  });

  /// Center x coordinate in image pixels.
  final double x;

  /// Center y coordinate in image pixels.
  final double y;

  /// Estimated module size in pixels.
  final double moduleSize;

  /// Number of scan-line confirmations merged into this pattern.
  final int count;

  /// Returns a new pattern combining this pattern with [other], weighting
  /// positions and module sizes by their confirmation [count]s.
  Pattern merge(Pattern other) {
    final combinedCount = count + other.count;
    return Pattern(
      x: (count * x + other.count * other.x) / combinedCount,
      y: (count * y + other.count * other.y) / combinedCount,
      moduleSize: (count * moduleSize + other.count * other.moduleSize) / combinedCount,
      count: combinedCount,
    );
  }

  /// Returns `true` if [other] likely describes the same pattern: centers
  /// within one module of each other and similar module sizes.
  bool equals(Pattern other) {
    if ((other.y - y).abs() <= other.moduleSize && (other.x - x).abs() <= other.moduleSize) {
      final diff = (other.moduleSize - moduleSize).abs();
      return diff <= 1.0 || diff <= moduleSize;
    }
    return false;
  }
}

/// Moves a pattern from a copy of an image to the image.
extension PatternScale on Pattern {
  /// Returns this pattern in an image that is [factor] times larger.
  Pattern scaledBy(double factor) => .new(x: x * factor, y: y * factor, moduleSize: moduleSize * factor, count: count);

  /// Returns this pattern in an image that has [columns] more pixels on the left and [rows] more pixels at the top.
  Pattern movedBy(int columns, int rows) =>
      columns == 0 && rows == 0 ? this : .new(x: x + columns, y: y + rows, moduleSize: moduleSize, count: count);
}
