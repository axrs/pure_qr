import 'dart:ui';

import '../code_type.dart';
import '../found_code.dart';
import '../geometry.dart';
import 'space.dart';

/// The focal length for a phone that does not tell it, as a part of the long side of a frame.
const defaultFocal = 0.8;

/// Changes positions in a frame to directions of the camera, and back.
class Lens {
  /// Creates the lens for frames of [frameSize] pixels, which the camera turned by [rotation] degrees. [focal] is the
  /// focal length as a part of the long side of a frame.
  Lens({required Size frameSize, required int rotation, double focal = defaultFocal})
    : _toUpright = FrameToPreview(
        frameSize: frameSize,
        rotation: rotation,
        previewSize: rotation % 180 == 0 ? frameSize : frameSize.flipped,
      ),
      _focal = focal * frameSize.longestSide;

  final FrameToPreview _toUpright;
  final double _focal;

  /// The size of an upright frame.
  Size get uprightSize => _toUpright.previewSize;

  /// The size of one pixel, as a part of the distance.
  double get pixel => 1 / _focal;

  /// Returns the direction of [point] of the frame. The z of the result is 1.
  Vec directionOf(Offset point) {
    final upright = _toUpright.map(point) - uprightSize.center(Offset.zero);
    return Vec(upright.dx / _focal, upright.dy / _focal, 1);
  }

  /// Returns the position of [point] of the camera in the upright frame. The z of [point] must be more than 0.
  Offset uprightOf(Vec point) =>
      uprightSize.center(Offset.zero) + Offset(point.x / point.z * _focal, point.y / point.z * _focal);

  /// Returns the code of [found] with the directions of its corners.
  Sighting sightingOf(FoundCode found) => Sighting(
    key: found.key,
    type: found.type,
    text: found.text,
    corners: [for (final corner in found.corners) directionOf(corner)],
  );
}

/// A code that the decoder found in one frame.
class Sighting {
  /// Creates a code with the directions of its four [corners]. The z of each direction is 1.
  const Sighting({required this.key, required this.type, required this.text, required this.corners});

  /// The value of [FoundCode.key].
  final String key;

  /// The kind of code.
  final CodeType type;

  /// The text of the code.
  final String text;

  /// The directions of the corners: top left, top right, bottom right, bottom left.
  final List<Vec> corners;

  /// The importance of each corner. The third corner of a QR code is a calculation from the other three, and it is wrong
  /// if the phone has a large angle to the code.
  List<double> get weights => type == CodeType.qr ? const [1, 1, 0.1, 1] : const [1, 1, 1, 1];

  /// The direction of the center.
  Vec get center => Vec.meanOf(corners);

  /// The longest side, as a part of the distance.
  double get size => sizeOf(corners);
}

/// Returns the length of the longest side of the box with the corners [corners].
double sizeOf(List<Vec> corners) =>
    [for (var i = 0; i < corners.length; i++) (corners[i] - corners[(i + 1) % corners.length]).length]
        .reduce((a, b) => a > b ? a : b);
