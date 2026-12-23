import 'package:pure_qr/src/christmas_emblems.dart' as christmas;
import 'package:pure_qr/src/drawing.dart';
import 'package:pure_qr/src/easter_emblems.dart' as easter;
import 'package:pure_qr/src/emblem_layer.dart';

/// A ready-made picture for the middle of a styled code.
///
/// An emblem is a drawing and not pixels. It is sharp at each size, in SVG, in pixels and in a PNG file.
enum QrEmblem {
  /// A Christmas tree with a star and baubles.
  christmasTree,

  /// A snowman with a hat and a scarf, on a night with snow.
  snowman,

  /// A candy cane with a green bow.
  candyCane,

  /// A golden bell with a red bow and holly.
  bell,

  /// A cookie of a small man, with icing and buttons.
  gingerbreadMan,

  /// An egg with bands, zigzags and dots.
  easterEgg,

  /// The face of a bunny.
  bunny,

  /// A chick that comes out of an egg.
  chick,

  /// Three tulips.
  tulips,

  /// A basket with eggs.
  easterBasket,
}

/// The drawing of each emblem.
const _emblems = <QrEmblem, List<QrLayer> Function(EmblemArea area)>{
  .christmasTree: christmas.christmasTree,
  .snowman: christmas.snowman,
  .candyCane: christmas.candyCane,
  .bell: christmas.bell,
  .gingerbreadMan: christmas.gingerbreadMan,
  .easterEgg: easter.easterEgg,
  .bunny: easter.bunny,
  .chick: easter.chick,
  .tulips: easter.tulips,
  .easterBasket: easter.easterBasket,
};

/// Returns the layers of [emblem] in [area], from the bottom to the top.
List<QrLayer> emblemLayers(QrEmblem emblem, EmblemArea area) => _emblems[emblem]?.call(area) ?? const [];
