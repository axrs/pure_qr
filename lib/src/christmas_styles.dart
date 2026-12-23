import 'package:pure_qr/src/logo.dart';
import 'package:pure_qr/src/style.dart';

/// Styles for Christmas. Each one has its own modules, finder patterns and picture in the middle.
///
/// Use [QrStyle.encode] to make the code, so that the code holds the picture.
abstract final class QrChristmasStyles {
  /// Presents, baubles and stars in red and green, with wreaths, and a Christmas tree in the middle.
  static const presents = QrStyle(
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

  /// Snowflakes and snowballs in the blue of ice, with a snowman in the middle.
  static const snow = QrStyle(
    modules: QrModuleStyle(shape: .snowflakes, fill: .solid(0xFF08407A), accentFill: .solid(0xFF1F62A8)),
    finders: QrFinderStyle(
      ring: .snow,
      center: .snow,
      ringFill: .solid(0xFF0A3D6B),
      ringAccentFill: .solid(0xFF3B7FC4),
      centerAccentFill: .solid(0xFF3B7FC4),
    ),
    background: .solid(0xFFF4FAFF),
    logo: QrLogo.emblem(.snowman),
  );

  /// Candy canes with white stripes and green peppermints, with a candy cane in the middle.
  static const candyCanes = QrStyle(
    modules: QrModuleStyle(
      shape: .candyCanes,
      size: 0.96,
      fill: .solid(0xFFC01722),
      accentFill: .solid(0xFF0F5132),
      detailFill: .solid(0xFFFFFFFF),
    ),
    finders: QrFinderStyle(
      ring: .peppermint,
      center: .peppermint,
      ringAccentFill: .solid(0xFF0F5132),
      centerAccentFill: .solid(0xFF7D0E16),
    ),
    background: .solid(0xFFFFFAF8),
    logo: QrLogo.emblem(.candyCane),
  );

  /// Strings of light bulbs in many colors on green wire, with a golden bell in the middle.
  static const lights = QrStyle(
    modules: QrModuleStyle(
      shape: .lights,
      fill: .linear(
        from: (x: 0, y: 0),
        to: (x: 1, y: 1),
        stops: [
          (offset: 0, color: 0xFFC62828),
          (offset: 0.3, color: 0xFFB34700),
          (offset: 0.5, color: 0xFF2E7D32),
          (offset: 0.7, color: 0xFF1565C0),
          (offset: 1, color: 0xFF7B1FA2),
        ],
      ),
      accentFill: .solid(0xFF16382A),
    ),
    finders: QrFinderStyle(
      ring: .garland,
      center: .garland,
      ringFill: .solid(0xFF16382A),
      ringAccentFill: .solid(0xFFC62828),
      centerFill: .solid(0xFFB3121D),
      centerAccentFill: .solid(0xFF16382A),
    ),
    background: .solid(0xFFFFFDF7),
    logo: QrLogo.emblem(.bell),
  );

  /// Gingerbread cookies with icing, with a gingerbread man in the middle.
  static const gingerbread = QrStyle(
    modules: QrModuleStyle(
      shape: .gingerbread,
      size: 0.92,
      fill: .solid(0xFF7A4419),
      accentFill: .solid(0xFFA31D1D),
      detailFill: .solid(0xFFFFF3E0),
    ),
    finders: QrFinderStyle(
      ring: .cookie,
      center: .cookie,
      ringAccentFill: .solid(0xFFA31D1D),
      centerAccentFill: .solid(0xFFA31D1D),
    ),
    background: .solid(0xFFFFF8EE),
    logo: QrLogo.emblem(.gingerbreadMan),
  );

  /// Each style, with its name in `QrStylePresets.themed`.
  static const all = {
    'christmasPresents': presents,
    'christmasSnow': snow,
    'christmasCandyCanes': candyCanes,
    'christmasLights': lights,
    'christmasGingerbread': gingerbread,
  };
}
