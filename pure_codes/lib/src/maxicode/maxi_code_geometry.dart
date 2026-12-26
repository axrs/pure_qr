import 'dart:math' as math;

import 'package:pure_codes/src/maxicode/maxi_code_layout.dart';

/// The distance between two rows. The unit of all the distances is the distance between two modules in a row.
final double kMaxiRowPitch = math.sqrt(3) / 2;

/// The distance from the top of the code to the center of the first row.
final double kMaxiTop = 1 / math.sqrt(3);

/// The width and the height of a code.
const double kMaxiWidth = 30;

/// See [kMaxiWidth].
final double kMaxiHeight = (kMaxiRows - 1) * kMaxiRowPitch + 2 * kMaxiTop;

/// The center of the rings. It is also the center of a module in the row 16.
const kMaxiMiddleColumn = 14.5;

/// See [kMaxiMiddleColumn].
const kMaxiMiddleRow = 16;

/// The distances from the center to the edges of the three dark rings, from the inner edge of the smallest ring.
///
/// The standard gives them in millimeters, for modules with a distance of 0.88 mm.
const kMaxiRings = [0.51 / 0.88, 1.18 / 0.88, 1.86 / 0.88, 2.53 / 0.88, 3.20 / 0.88, 3.87 / 0.88];

/// Returns the horizontal position of the center of a module. The rows with an odd number start half a module later.
double maxiColumnOf(int row, int column) => column + (row.isOdd ? 1 : 0.5);
