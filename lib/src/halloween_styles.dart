import 'package:pure_qr/src/logo.dart';
import 'package:pure_qr/src/style.dart';

/// Styles for Halloween. Each one has its own modules, finder patterns and picture in the middle.
///
/// Use [QrStyle.encode] to make the code, so that the code holds the picture.
abstract final class QrHalloweenStyles {
  /// Pumpkins with green stems, and a pumpkin with a face in the middle.
  static const pumpkins = QrStyle(
    modules: QrModuleStyle(
      shape: .pumpkins,
      fill: .solid(0xFFB34200),
      accentFill: .solid(0xFF2F5A22),
      detailFill: .solid(0xFFFFE27A),
    ),
    finders: QrFinderStyle(
      ring: .pumpkin,
      center: .pumpkin,
      ringFill: .solid(0xFF26491B),
      ringAccentFill: .solid(0xFF4A7A35),
      centerFill: .solid(0xFFB34200),
      centerAccentFill: .solid(0xFF6B2600),
    ),
    background: .solid(0xFFFFF9EE),
    logo: QrLogo.emblem(.jackOLantern),
  );

  /// Ghosts in violet and slate with rings of mist, and a ghost in the night in the middle.
  static const ghosts = QrStyle(
    modules: QrModuleStyle(
      shape: .ghosts,
      fill: .solid(0xFF4A2A7F),
      accentFill: .solid(0xFF33475E),
      detailFill: .solid(0xFFFFFFFF),
    ),
    finders: QrFinderStyle(
      ring: .mist,
      center: .mist,
      ringFill: .solid(0xFF33475E),
      ringAccentFill: .solid(0xFF5F7690),
      centerFill: .solid(0xFF5A35A0),
      centerAccentFill: .solid(0xFF1D0F38),
    ),
    background: .solid(0xFFFAF7FF),
    logo: QrLogo.emblem(.ghost),
  );

  /// Bats and moons, with a bat in front of a full moon in the middle.
  static const bats = QrStyle(
    modules: QrModuleStyle(shape: .bats, fill: .solid(0xFF241A3D), accentFill: .solid(0xFF9A5A00)),
    finders: QrFinderStyle(
      ring: .moon,
      center: .moon,
      ringFill: .solid(0xFF8A5000),
      ringAccentFill: .solid(0xFF6B3D00),
      centerAccentFill: .solid(0xFF241A3D),
    ),
    background: .solid(0xFFFFFAEB),
    logo: QrLogo.emblem(.bat),
  );

  /// Spiders on threads with webs, and a spider in the middle.
  static const spiders = QrStyle(
    modules: QrModuleStyle(shape: .spiders, fill: .solid(0xFF1C1430), accentFill: .solid(0xFF6B4FA0)),
    finders: QrFinderStyle(
      ring: .web,
      center: .web,
      ringFill: .solid(0xFF3A2466),
      ringAccentFill: .solid(0xFF7A5DB5),
      centerFill: .solid(0xFF8A3A00),
      centerAccentFill: .solid(0xFF1C1430),
    ),
    background: .solid(0xFFF8F5FF),
    logo: QrLogo.emblem(.spider),
  );

  /// Candies in paper and candy corn, with lollipops, and a piece of candy corn in the middle.
  static const candies = QrStyle(
    modules: QrModuleStyle(
      shape: .candies,
      fill: .solid(0xFFB34200),
      accentFill: .solid(0xFF5E2A91),
      detailFill: .solid(0xFFFFE27A),
    ),
    finders: QrFinderStyle(
      ring: .lollipop,
      center: .lollipop,
      ringFill: .solid(0xFF5E2A91),
      ringAccentFill: .solid(0xFFB34200),
      centerFill: .solid(0xFFB34200),
      centerAccentFill: .solid(0xFF5E2A91),
    ),
    background: .solid(0xFFFFFAF0),
    logo: QrLogo.emblem(.candyCorn),
  );

  /// Each style, with its name in `QrStylePresets.themed`.
  static const all = {
    'halloweenPumpkins': pumpkins,
    'halloweenGhosts': ghosts,
    'halloweenBats': bats,
    'halloweenSpiders': spiders,
    'halloweenCandies': candies,
  };
}
