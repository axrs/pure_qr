import 'package:pure_codes/src/core/bitmap.dart';

/// Returns [bitmap] with larger areas of one color: dark areas, or light areas if [isDark] is `false`.
///
/// Each area grows by [distance] pixels to each side. Thus a cut in a ring closes, if its width is not more than two
/// times the distance.
Bitmap closeGaps(Bitmap bitmap, {required bool isDark, required int distance}) {
  final Bitmap(:width, :height, :wordsPerRow) = bitmap;
  final out = Bitmap(width: width, height: height)
    ..rectV(c: (x: 0, y: 0), size: (width: width, height: height), v: false);
  final flip = isDark ? 0 : 0xFFFFFFFF;
  final rows = [for (var y = 0; y < height; y++) _growRow(bitmap, y, flip: flip, distance: distance)];
  for (var y = 0; y < height; y++) {
    for (var i = 0; i < wordsPerRow; i++) {
      var word = 0;
      for (var row = y < distance ? 0 : y - distance; row <= y + distance && row < height; row++) {
        word |= rows[row][i];
      }
      out.valueWords[y * wordsPerRow + i] = (word ^ flip) & (i == wordsPerRow - 1 ? bitmap.tailMask : 0xFFFFFFFF);
    }
  }
  return out;
}

/// Returns a row in which each pixel is set if a pixel up to [distance] away is set. The [flip] inverts the row first.
List<int> _growRow(Bitmap bitmap, int y, {required int flip, required int distance}) {
  final count = bitmap.wordsPerRow;
  final start = y * count;
  var row = [
    for (var i = 0; i < count; i++)
      (bitmap.valueWords[start + i] ^ flip) & (i == count - 1 ? bitmap.tailMask : 0xFFFFFFFF),
  ];
  for (var step = 0; step < distance; step++) {
    row = [
      for (var i = 0; i < count; i++)
        row[i] |
            (row[i] << 1 & 0xFFFFFFFF) |
            (row[i] >> 1) |
            (i > 0 ? row[i - 1] >> 31 : 0) |
            (i + 1 < count ? (row[i + 1] & 1) << 31 : 0),
    ];
  }
  return row;
}
