import 'package:pure_qr/src/logo.dart';
import 'package:pure_qr/src/style.dart';

/// Styles for Easter. Each one has its own modules, finder patterns and picture in the middle.
///
/// Use [QrStyle.encode] to make the code, so that the code holds the picture.
abstract final class QrEasterStyles {
  /// Painted eggs in violet and teal with bands, with a large egg in the middle.
  static const eggs = QrStyle(
    modules: QrModuleStyle(
      shape: .easterEggs,
      fill: .solid(0xFF6A2C91),
      accentFill: .solid(0xFF00695C),
      detailFill: .solid(0xFFFFE08A),
    ),
    finders: QrFinderStyle(
      ring: .easterEgg,
      center: .easterEgg,
      ringAccentFill: .solid(0xFFA8326E),
      centerFill: .solid(0xFF00695C),
      centerAccentFill: .solid(0xFF6A2C91),
    ),
    background: .solid(0xFFFFFBF2),
    logo: QrLogo.emblem(.easterEgg),
  );

  /// The heads of bunnies in brown and pink, with the prints of paws, and a bunny in the middle.
  static const bunnies = QrStyle(
    modules: QrModuleStyle(
      shape: .bunnies,
      fill: .solid(0xFF6B4636),
      accentFill: .solid(0xFFA8326E),
      detailFill: .solid(0xFFFFE3EC),
    ),
    finders: QrFinderStyle(ring: .paw, center: .paw, centerAccentFill: .solid(0xFFA8326E)),
    background: .solid(0xFFFFF7F9),
    logo: QrLogo.emblem(.bunny),
  );

  /// Chicks in dark gold with orange beaks, with nests, and a chick in an egg in the middle.
  static const chicks = QrStyle(
    modules: QrModuleStyle(
      shape: .chicks,
      fill: .solid(0xFF855300),
      accentFill: .solid(0xFFB23A00),
      detailFill: .solid(0xFFFFFFFF),
    ),
    finders: QrFinderStyle(
      ring: .nest,
      center: .nest,
      ringFill: .solid(0xFF5F3B14),
      ringAccentFill: .solid(0xFF8C5A20),
      centerFill: .solid(0xFF1F6F7A),
      centerAccentFill: .solid(0xFF0C3F47),
    ),
    background: .solid(0xFFFFFAE6),
    logo: QrLogo.emblem(.chick),
  );

  /// Flowers in magenta and tulips with green leaves, with chains of daisies, and tulips in the middle.
  static const flowers = QrStyle(
    modules: QrModuleStyle(
      shape: .flowers,
      fill: .solid(0xFF2A6B33),
      accentFill: .solid(0xFFA62A74),
      detailFill: .solid(0xFFFFD34D),
    ),
    finders: QrFinderStyle(
      ring: .daisy,
      center: .daisy,
      ringAccentFill: .solid(0xFFA62A74),
      centerFill: .solid(0xFFA62A74),
      centerAccentFill: .solid(0xFF6B1A4B),
    ),
    background: .solid(0xFFF9FFF4),
    logo: QrLogo.emblem(.tulips),
  );

  /// Carrots with green leaves, and clover, with baskets as finder patterns, and a basket of eggs in the middle.
  static const carrots = QrStyle(
    modules: QrModuleStyle(
      shape: .carrots,
      fill: .solid(0xFFB5430A),
      accentFill: .solid(0xFF2A6B33),
      detailFill: .solid(0xFFFFC48A),
    ),
    finders: QrFinderStyle(
      ring: .basket,
      center: .basket,
      ringFill: .solid(0xFF6B3E14),
      ringAccentFill: .solid(0xFF9A5B22),
      centerAccentFill: .solid(0xFF9A5B22),
    ),
    background: .solid(0xFFFFFBF0),
    logo: QrLogo.emblem(.easterBasket),
  );

  /// Each style, with its name in `QrStylePresets.themed`.
  static const all = {
    'easterEggs': eggs,
    'easterBunnies': bunnies,
    'easterChicks': chicks,
    'easterFlowers': flowers,
    'easterCarrots': carrots,
  };
}
