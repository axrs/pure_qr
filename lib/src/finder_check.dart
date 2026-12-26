import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/pattern.dart';

/// The largest number of modules with the wrong color, of the 75 modules that the check reads.
///
/// In the photos of `task benchmark:detection`, the codes on flat paper had 7 or less, and those on bent paper had 23 or
/// less. Of the trios in an image with only noise, 95% had 25 or more.
const _maxErrors = 24;

/// Returns `true` if the centers of the three finder patterns of [trio] have the correct colors for a code of [size]
/// modules.
///
/// Most trios of an image with noise are not a code. This check needs only the three patterns, so it is much faster than
/// the search for the fourth corner.
bool hasFinderCores(Bitmap bitmap, FinderPoints trio, {required int size}) {
  final (topLeft, topRight, bottomLeft) = trio;
  final arm = size - 7;
  final right = (x: (topRight.x - topLeft.x) / arm, y: (topRight.y - topLeft.y) / arm);
  final down = (x: (bottomLeft.x - topLeft.x) / arm, y: (bottomLeft.y - topLeft.y) / arm);
  var errors = 0;
  for (final center in [topLeft, topRight, bottomLeft]) {
    for (var v = -2; v <= 2; v++) {
      for (var u = -2; u <= 2; u++) {
        final x = (center.x + u * right.x + v * down.x).floor();
        final y = (center.y + u * right.y + v * down.y).floor();
        // The 3 x 3 modules in the middle are dark, and the ring around them is light.
        final isDark = u.abs() < 2 && v.abs() < 2;
        final isCorrect = bitmap.isInside(x: x, y: y) && bitmap.get(x: x, y: y) == isDark;
        if (!isCorrect && ++errors > _maxErrors) return false;
      }
    }
  }
  return true;
}
