/// A rectangle within an image, in pixels.
class QrRect {
  /// Creates a rectangle.
  const QrRect({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });

  /// Left edge in pixels.
  final int left;

  /// Top edge in pixels.
  final int top;

  /// Width in pixels.
  final int width;

  /// Height in pixels.
  final int height;

  /// Right edge in pixels.
  int get right => left + width;

  /// Bottom edge in pixels.
  int get bottom => top + height;

  @override
  String toString() => 'QrRect(left: $left, top: $top, width: $width, height: $height)';
}

/// Axis-aligned bounding box of a QR code within the source image, in pixels.
class QrBounds {
  /// Creates a bounding box from its edge coordinates.
  const QrBounds({
    required this.minX,
    required this.minY,
    required this.maxX,
    required this.maxY,
  });

  /// Left edge in pixels.
  final double minX;

  /// Top edge in pixels.
  final double minY;

  /// Right edge in pixels.
  final double maxX;

  /// Bottom edge in pixels.
  final double maxY;

  /// Width of the bounding box in pixels.
  double get width => maxX - minX;

  /// Height of the bounding box in pixels.
  double get height => maxY - minY;

  @override
  String toString() => 'QrBounds(minX: $minX, minY: $minY, maxX: $maxX, maxY: $maxY)';
}
