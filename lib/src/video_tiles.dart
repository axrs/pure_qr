import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_qr/src/image.dart';
import 'package:pure_qr/src/variants.dart';

/// The number of pixels that a tile has in common with the next tile. A smaller code is complete in one of them.
const _overlap = 128;

/// The slow searches, with the side of a tile in pixels.
///
/// The sides come from measurements: each tile needs approximately the same time.
enum _Search {
  /// For pale codes.
  pale(side: 768, variants: paleVariantsOf),

  /// For codes with very small modules.
  small(side: 544, variants: smallVariantsOf),

  /// For codes in a shadow.
  shadow(side: 544, variants: shadowVariantsOf);

  const _Search({required this.side, required this.variants});

  final int side;
  final Iterable<Variant> Function(QrImage tile, Origin origin) variants;
}

typedef _Tile = ({_Search search, int left, int top});

/// Returns the slow variants for one frame of a video. The [turn] is the number of the search.
///
/// All the slow variants need much more time than a video has for one frame. Thus each turn is one search in one tile of
/// the frame. After [tileCountOf] turns, each search was in all the tiles. The image [gray] must be grayscale, with no
/// padding.
Iterable<Variant> tileVariantsOf(QrImage gray, {required int turn}) {
  final tiles = _tilesOf(gray.width, gray.height);
  final (:search, :left, :top) = tiles[turn % tiles.length];
  return search.variants(_cut(gray, left: left, top: top, side: search.side), (x: left, y: top));
}

/// Returns the number of turns after which the searches start again at the first tile.
int tileCountOf(int width, int height) => _tilesOf(width, height).length;

List<_Tile> _tilesOf(int width, int height) => [
  for (final search in _Search.values)
    for (final top in _startsOf(height, side: search.side))
      for (final left in _startsOf(width, side: search.side)) (search: search, left: left, top: top),
];

/// Returns the first pixel of each tile in one direction. The last tile ends at the end of the image.
Iterable<int> _startsOf(int length, {required int side}) {
  if (length <= side) return const [0];
  final count = ((length - _overlap) / (side - _overlap)).ceil();
  return [for (var i = 0; i < count; i++) (length - side) * i ~/ (count - 1)];
}

QrImage _cut(QrImage gray, {required int left, required int top, required int side}) {
  final width = math.min(side, gray.width);
  final height = math.min(side, gray.height);
  final data = Uint8List(width * height);
  for (var y = 0; y < height; y++) {
    data.setRange(y * width, (y + 1) * width, gray.data, (top + y) * gray.width + left);
  }
  return QrImage(width: width, height: height, data: data, format: .grayscale);
}
