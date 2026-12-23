import 'package:pure_qr/src/logo.dart';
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

  /// Navy squares with cut corners, and finder patterns of the same shape, for a business card or a report.
  static const professional = QrStyle(
    modules: QrModuleStyle(shape: .octagon, size: 0.92, fill: .solid(0xFF0B2545)),
    finders: QrFinderStyle(ring: .octagon, center: .octagon, centerFill: .solid(0xFF13315C)),
  );

  /// The pixels of a screen, in the color of text on a code page, with a violet center in each finder pattern.
  static const dev = QrStyle(
    modules: QrModuleStyle(shape: .pixel, fill: .solid(0xFF24292F)),
    finders: QrFinderStyle(ring: .pixel, center: .pixel, centerFill: .solid(0xFF8250DF)),
    background: .solid(0xFFF6F8FA),
  );

  /// Hearts in a gradient of magenta, violet and blue, with flower finder patterns.
  static const fun = QrStyle(
    modules: QrModuleStyle(
      shape: .heart,
      fill: .linear(
        from: (x: 0, y: 0),
        to: (x: 1, y: 1),
        stops: [(offset: 0, color: 0xFFC2185B), (offset: 0.5, color: 0xFF7B1FA2), (offset: 1, color: 0xFF1565C0)],
      ),
    ),
    finders: QrFinderStyle(
      ring: .flower,
      center: .flower,
      ringFill: .solid(0xFFAD1457),
      centerFill: .solid(0xFF00796B),
    ),
  );

  /// The drawing of an engineer: dark blue plus signs on pale blue paper, with notched finder patterns.
  static const blueprint = QrStyle(
    modules: QrModuleStyle(shape: .plus, fill: .solid(0xFF0D3B66)),
    finders: QrFinderStyle(ring: .notched, center: .notched),
    background: .solid(0xFFE3F2FD),
  );

  /// Paper confetti in many colors, with finder patterns of beads.
  static const confetti = QrStyle(
    modules: QrModuleStyle(
      shape: .confetti,
      fill: .linear(
        from: (x: 0, y: 0),
        to: (x: 1, y: 0.3),
        stops: [
          (offset: 0, color: 0xFFC62828),
          (offset: 0.25, color: 0xFF6A1B9A),
          (offset: 0.5, color: 0xFF1565C0),
          (offset: 0.75, color: 0xFF2E7D32),
          (offset: 1, color: 0xFFBF360C),
        ],
      ),
    ),
    finders: QrFinderStyle(ring: .beads, center: .beads, ringFill: .solid(0xFF37474F), centerFill: .solid(0xFFAD1457)),
  );

  /// The office of a telegraph: dahs in ink and dits in brass on paper tape.
  static const morse = QrStyle(
    modules: QrModuleStyle(
      shape: .morse,
      size: 0.86,
      fill: .solid(0xFF2A2018),
      accentFill: .solid(0xFF7A5A20),
    ),
    finders: QrFinderStyle(
      ring: .telegraph,
      center: .telegraph,
      centerAccentFill: .solid(0xFF7A5A20),
      ringAccentFill: .solid(0xFF7A5A20),
    ),
    background: .solid(0xFFFFFAEC),
  );

  /// Presents, baubles and stars in red and green, with wreaths, and a Christmas tree in the middle.
  ///
  /// Use [QrStyle.encode] to make the code, so that the code holds the emblem.
  static const christmasPresents = QrStyle(
    modules: QrModuleStyle(
      shape: .gifts,
      size: 0.92,
      fill: .solid(0xFFB3121D),
      accentFill: .solid(0xFF0F5132),
      detailFill: .solid(0xFFF2B632),
    ),
    finders: QrFinderStyle(
      ring: .wreath,
      center: .wreath,
      ringFill: .solid(0xFF0F5132),
      ringAccentFill: .solid(0xFFB3121D),
      centerFill: .solid(0xFFB3121D),
      centerAccentFill: .solid(0xFF0F5132),
    ),
    background: .solid(0xFFFFFDF7),
    logo: QrLogo.emblem(.christmasTree),
  );

  /// Each style that has its own picture in the middle, with its name.
  ///
  /// These styles are not in [all], because a code must have sufficient error correction for the picture. Use
  /// [QrStyle.encode] to make the code.
  static const themed = {'christmasPresents': christmasPresents};

  /// Each style with no picture in the middle, with its name. A code with any error correction level can use it.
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
    'professional': professional,
    'dev': dev,
    'fun': fun,
    'blueprint': blueprint,
    'confetti': confetti,
    'morse': morse,
  };
}
