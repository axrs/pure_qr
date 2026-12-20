import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_qr/src/bitmap.dart';

// The filter calculates 32 pixels at the same time. A sum of some pixels then needs more than one word: the first word
// has the bits with the value 1, the second word has the bits with the value 2, and so on.

const int _all = 0xFFFFFFFF;

/// The sums of each pixel of a row and of the pixels to its left and right. Each sum is from 0 to 3.
typedef _RowSums = ({Uint32List ones, Uint32List twos});

/// Returns [bitmap] without isolated pixels.
///
/// Each pixel gets the color that 5 or more of the 9 pixels in its 3 x 3 neighborhood have. Outside the bitmap, the
/// pixels have the color of the nearest pixel. The function writes to [out] if it is not `null`.
Bitmap despeckle(Bitmap bitmap, {Bitmap? out}) {
  final Bitmap(:width, :height, :wordsPerRow) = bitmap;
  final result = (out ?? Bitmap(width: width, height: height))..reset(width: width, height: height);
  // Three rows are sufficient, because a row of the result needs only the rows above and below it.
  final sums = [for (var i = 0; i < 3; i++) (ones: Uint32List(wordsPerRow), twos: Uint32List(wordsPerRow))];
  _sumRow(bitmap, y: 0, out: sums[0]);
  for (var y = 0; y < height; y++) {
    if (y + 1 < height) _sumRow(bitmap, y: y + 1, out: sums[(y + 1) % 3]);
    final above = sums[math.max(0, y - 1) % 3];
    final below = sums[math.min(height - 1, y + 1) % 3];
    _writeMajority([above, sums[y % 3], below], y: y, out: result);
  }
  return result;
}

void _sumRow(Bitmap bitmap, {required int y, required _RowSums out}) {
  final words = bitmap.valueWords;
  final start = y * bitmap.wordsPerRow;
  final last = bitmap.wordsPerRow - 1;
  final lastPixel = 1 << ((bitmap.width - 1) & 31);
  for (var i = 0; i <= last; i++) {
    final center = words[start + i];
    // At the two ends of the row, the pixel is its own neighbor.
    final carryLeft = i == 0 ? center & 1 : words[start + i - 1] >> 31;
    final carryRight = i == last ? center & lastPixel : (words[start + i + 1] << 31) & _all;
    final left = ((center << 1) & _all) | carryLeft;
    final right = (center >> 1) | carryRight;
    out.ones[i] = left ^ center ^ right;
    out.twos[i] = _majority(left, center, right);
  }
}

void _writeMajority(List<_RowSums> rows, {required int y, required Bitmap out}) {
  final [above, middle, below] = rows;
  final last = out.wordsPerRow - 1;
  for (var i = 0; i <= last; i++) {
    final ones = above.ones[i] ^ middle.ones[i] ^ below.ones[i];
    final twosOfOnes = _majority(above.ones[i], middle.ones[i], below.ones[i]);
    final twosOfTwos = above.twos[i] ^ middle.twos[i] ^ below.twos[i];
    final foursOfTwos = _majority(above.twos[i], middle.twos[i], below.twos[i]);
    final twos = twosOfOnes ^ twosOfTwos;
    final carry = twosOfOnes & twosOfTwos;
    final fours = carry ^ foursOfTwos;
    final eights = carry & foursOfTwos;
    final mask = i == last ? out.tailMask : _all;
    // The sum is 5 or more.
    out.valueWords[y * out.wordsPerRow + i] = (eights | (fours & (twos | ones))) & mask;
    out.definedWords[y * out.wordsPerRow + i] = mask;
  }
}

/// Returns the bits that are set in two or more of the words.
@pragma('vm:prefer-inline')
int _majority(int a, int b, int c) => (a & b) | (c & (a ^ b));
