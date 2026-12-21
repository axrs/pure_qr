import 'package:pure_qr/src/style.dart';

/// Ready-made styles. Each style has a high contrast, and the decoder of this package reads it.
///
/// [all] gives each style with its name, for example for a list in an app.
abstract final class QrStylePresets {
  /// Black squares on white, as the QR standard shows.
  static const classic = QrStyle();

  /// Round squares that join, in dark slate, with round finder patterns.
  static const soft = QrStyle(
    modules: QrModuleStyle(shape: .connected, fill: .solid(0xFF263238)),
    finders: QrFinderStyle(ring: .rounded, center: .rounded),
  );

  /// Dots, with round finder patterns.
  static const dots = QrStyle(
    modules: QrModuleStyle(shape: .dot, size: 0.9, fill: .solid(0xFF212121)),
    finders: QrFinderStyle(ring: .circle, center: .circle),
  );

  /// Blue to violet, with leaf finder patterns.
  static const ocean = QrStyle(
    modules: QrModuleStyle(
      shape: .rounded,
      fill: .linear(
        from: (x: 0, y: 0),
        to: (x: 1, y: 1),
        stops: [(offset: 0, color: 0xFF0D47A1), (offset: 1, color: 0xFF4A148C)],
      ),
    ),
    finders: QrFinderStyle(ring: .leaf, center: .leaf, centerFill: .solid(0xFF00838F)),
  );

  /// Deep red to orange on cream, with diamonds.
  static const sunset = QrStyle(
    modules: QrModuleStyle(
      shape: .diamond,
      fill: .linear(
        from: (x: 0, y: 1),
        to: (x: 1, y: 0),
        stops: [(offset: 0, color: 0xFF8E0E00), (offset: 1, color: 0xFFB33F00)],
      ),
    ),
    finders: QrFinderStyle(ring: .rounded, center: .circle, ringFill: .solid(0xFF6D0A00)),
    background: .solid(0xFFFFF8E7),
  );

  /// Dark green vertical bars, as the stems of plants.
  static const forest = QrStyle(
    modules: QrModuleStyle(shape: .verticalBars, size: 0.85, fill: .solid(0xFF1B5E20)),
    finders: QrFinderStyle(ring: .rounded, center: .leaf),
    background: .solid(0xFFF1F8E9),
  );

  /// A picture that a child colors with crayons, with finder patterns drawn by hand.
  static const crayon = QrStyle(
    modules: QrModuleStyle(
      shape: .crayon,
      fill: .linear(
        from: (x: 0, y: 0),
        to: (x: 1, y: 1),
        stops: [(offset: 0, color: 0xFF1A3C8F), (offset: 0.5, color: 0xFF6A1B9A), (offset: 1, color: 0xFFB0280E)],
      ),
    ),
    finders: QrFinderStyle(
      ring: .sketch,
      center: .sketch,
      ringFill: .solid(0xFF263238),
      centerFill: .solid(0xFFC62828),
    ),
    background: .solid(0xFFFFFDF5),
  );

  /// The traces of a circuit board, dark green on a pale board.
  static const circuit = QrStyle(
    modules: QrModuleStyle(shape: .circuit, fill: .solid(0xFF004D40)),
    finders: QrFinderStyle(ring: .rounded, center: .square, centerFill: .solid(0xFF8D6E00)),
    background: .solid(0xFFE8F5E9),
  );

  /// Dots in waves from the center, in a radial gradient of dark teal to indigo.
  static const ripple = QrStyle(
    modules: QrModuleStyle(
      shape: .ripple,
      fill: .radial(
        center: (x: 0.5, y: 0.5),
        radius: 0.7,
        stops: [(offset: 0, color: 0xFF004D40), (offset: 1, color: 0xFF1A237E)],
      ),
    ),
    finders: QrFinderStyle(ring: .circle, center: .circle),
  );

  /// Red cross-stitch on linen.
  static const stitch = QrStyle(
    modules: QrModuleStyle(shape: .crossStitch, fill: .solid(0xFF9B1B1B)),
    finders: QrFinderStyle(ring: .sketch, center: .square, ringFill: .solid(0xFF5D1010)),
    background: .solid(0xFFF5EFE0),
  );

  /// Each style, with its name.
  static const all = {
    'classic': classic,
    'soft': soft,
    'dots': dots,
    'ocean': ocean,
    'sunset': sunset,
    'forest': forest,
    'crayon': crayon,
    'circuit': circuit,
    'ripple': ripple,
    'stitch': stitch,
  };
}
