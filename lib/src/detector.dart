import 'package:pure_qr/src/alignment.dart';
import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/debug.dart';
import 'package:pure_qr/src/decoder_state.dart';
import 'package:pure_qr/src/finder.dart';
import 'package:pure_qr/src/image_point.dart';
import 'package:pure_qr/src/info.dart';
import 'package:pure_qr/src/module_size.dart';
import 'package:pure_qr/src/pattern.dart';
import 'package:pure_qr/src/perspective.dart';

/// The modules of a code, and its patterns in the image: top left, top right, bottom right, bottom left.
typedef DetectedCode = ({Bitmap bits, List<Pattern> points});

/// The distance from the edge of a code to the center of a finder pattern, in modules.
const kFinderCenter = 3.5;

/// The distance from the edge of a code to the center of the last alignment pattern, in modules.
const _alignmentCenter = 6.5;

/// The search areas for the alignment pattern, in modules. The small area is fast and has few false patterns.
const _alignmentAllowances = [4.0, 8.0, 16.0];

/// Finds codes in a black and white image.
class Detector {
  /// Detects one code in [bitmap].
  ///
  /// The search also finds a light code on a dark background. The parameter [strict] is for `findFinder`.
  ///
  /// Throws an [Exception] if there is no code.
  static DetectedCode detect(Bitmap bitmap, {bool strict = true, QrDecoderState? state}) {
    final buffers = buffersOf(state);
    var source = bitmap;
    FinderPoints trio;
    try {
      trio = _findTrio(source, strict: strict, buffers: buffers);
    } on Exception catch (_) {
      // The image has no dark finder patterns on a light background.
      source = bitmap.negated();
      trio = _findTrio(source, strict: strict, buffers: buffers);
    }
    return detectTrio(bm: source, trio: trio, buffers: buffers);
  }

  static FinderPoints _findTrio(Bitmap bitmap, {required bool strict, required DecoderBuffers buffers}) {
    try {
      return findFinder(bitmap, strict: strict, buffers: buffers);
    } on Exception catch (_) {
      // The fast search can miss a small code in a large image.
      return findFinder(bitmap, exhaustive: true, strict: strict, buffers: buffers);
    }
  }

  /// Reads the modules of the code with the finder patterns [trio].
  ///
  /// Throws an [Exception] if the size of the code is not possible.
  static DetectedCode detectTrio({required Bitmap bm, required FinderPoints trio, DecoderBuffers? buffers}) {
    final (topLeft, topRight, bottomLeft) = trio;
    final moduleSize = (measureModuleSize(bm, topLeft, topRight) + measureModuleSize(bm, topLeft, bottomLeft)) / 2.0;
    if (moduleSize.isNaN || moduleSize < 1.0) throw Exception('invalid moduleSize = $moduleSize');
    final size = _estimateSize(trio, moduleSize: moduleSize);
    qrLog(() => 'Detector.detect: moduleSize=$moduleSize, size=$size');

    final alignment = _tryFindAlignment(bm, trio, size: size, moduleSize: moduleSize);
    final bottomRight = alignment ?? _parallelogramCorner(trio, moduleSize: moduleSize);
    final points = [topLeft, topRight, bottomRight, bottomLeft];
    final bits = sampleCode(
      bm,
      size: size,
      from: [for (final point in points) centerOf(point)],
      to: _modulesOf(size, hasAlignment: alignment != null),
      out: buffers?.sampled,
    );
    return (bits: bits, points: points);
  }
}

/// Returns the number of modules on a side, which is always `4 * n + 1`.
int _estimateSize(FinderPoints trio, {required double moduleSize}) {
  final (topLeft, topRight, bottomLeft) = trio;
  int modulesTo(Pattern other) => (distanceBetween(centerOf(topLeft), centerOf(other)) / moduleSize + 0.5).toInt();

  final estimate = (modulesTo(topRight) + modulesTo(bottomLeft)) ~/ 2 + 7;
  final size = estimate + const [1, 0, -1, -2][estimate % 4];
  final version = (size - 17) ~/ 4;
  if (version < 1 || version > 40) throw Exception('invalid size = $size');
  return size;
}

/// Returns the position that makes a parallelogram with the finder patterns.
Pattern _parallelogramCorner(FinderPoints trio, {required double moduleSize}) {
  final (topLeft, topRight, bottomLeft) = trio;
  return Pattern(
    x: topRight.x - topLeft.x + bottomLeft.x,
    y: topRight.y - topLeft.y + bottomLeft.y,
    moduleSize: moduleSize,
  );
}

/// Returns the alignment pattern nearest to the bottom right corner, or `null` if there is none.
Pattern? _tryFindAlignment(Bitmap bitmap, FinderPoints trio, {required int size, required double moduleSize}) {
  if (QrInfo.alignmentPatterns(version: (size - 17) ~/ 4).isEmpty) return null;
  final topLeft = trio.$1;
  final corner = _parallelogramCorner(trio, moduleSize: moduleSize);
  final scale = 1.0 - 3.0 / (size - 7);
  final estimate = Pattern(
    x: topLeft.x + scale * (corner.x - topLeft.x),
    y: topLeft.y + scale * (corner.y - topLeft.y),
    moduleSize: moduleSize,
  );
  for (final allowance in _alignmentAllowances) {
    try {
      return findAlignment(bm: bitmap, est: estimate, allowanceFactor: allowance);
    } on Exception catch (_) {
      // Try the next, larger area. The code can also be read without the pattern.
    }
  }
  return null;
}

/// Returns the positions of the four patterns in a code of [size] modules.
List<ImagePoint> _modulesOf(int size, {required bool hasAlignment}) {
  final far = size - kFinderCenter;
  final corner = hasAlignment ? size - _alignmentCenter : far;
  return [
    (x: kFinderCenter, y: kFinderCenter),
    (x: far, y: kFinderCenter),
    (x: corner, y: corner),
    (x: kFinderCenter, y: far),
  ];
}
