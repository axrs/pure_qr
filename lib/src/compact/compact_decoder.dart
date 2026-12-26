import 'package:pure_qr/src/binarizer.dart';
import 'package:pure_qr/src/compact/compact_finder.dart';
import 'package:pure_qr/src/compact/compact_reader.dart';
import 'package:pure_qr/src/compact/compact_result.dart';
import 'package:pure_qr/src/compact/compact_version.dart';
import 'package:pure_qr/src/compact/gray_view.dart';
import 'package:pure_qr/src/image.dart';
import 'package:pure_qr/src/image_check.dart';
import 'package:pure_qr/src/image_point.dart';
import 'package:pure_qr/src/result.dart';
import 'package:pure_qr/src/trio_search.dart';
import 'package:pure_qr/src/variants.dart';

/// Decodes Micro QR codes and rMQR codes from the pixels of an image.
///
/// `QrDecoder` does not read these codes, and this decoder does not read QR codes.
abstract final class CompactQrDecoder {
  /// Decodes the codes in [image].
  ///
  /// The result is a [QrSuccess] with a list of the codes. The list is empty if the image has no code that the decoder
  /// can read. Use [formats] to select the kinds of code. If [stopAtFirst] is `true`, the decoder stops after one code.
  ///
  /// The result is a [QrFailure] if the data of the image is too short, or if the image is too small.
  static QrResult<List<CompactQrResult>> decode(
    QrImage image, {
    Set<CompactQrFormat> formats = const {.micro, .rectangular},
    bool stopAtFirst = false,
  }) {
    if (failureOfImage<List<CompactQrResult>>(image) case final failure?) return failure;
    final results = _Scanner(formats).scan(image);
    return QrSuccess([...stopAtFirst ? results.take(1) : results]);
  }
}

/// Finds the codes of one image.
final class _Scanner {
  _Scanner(this._formats);

  final Set<CompactQrFormat> _formats;

  /// The corners of the codes that the scanner found.
  final List<List<ImagePoint>> _found = [];

  Iterable<CompactQrResult> scan(QrImage image) sync* {
    for (final variant in clearVariantsOf(Binarizer.measure(image))) {
      final view = GrayView(variant.gray.image);
      for (final pattern in findPatterns(variant.bitmap)) {
        final center = (x: pattern.x * variant.scale, y: pattern.y * variant.scale);
        if (_found.any((corners) => _isInside(corners, center))) continue;
        final code = _readAt((x: pattern.x, y: pattern.y), view, moduleSize: pattern.moduleSize);
        if (code == null) continue;
        final result = _scaled(code, variant.scale);
        _found.add(result.corners);
        yield result;
      }
    }
  }

  CompactQrResult? _readAt(ImagePoint center, GrayView view, {required double moduleSize}) {
    // The negative of a code has a light center. The reader needs a dark one.
    final gray = _isLight(view, center, moduleSize) ? view.negative : view;
    final map = mapFinder(gray, center, moduleSize: moduleSize);
    if (map == null) return null;
    for (final turned in turnsOf(map)) {
      final result = readCompact(turned, gray, _formats);
      if (result != null) return result;
    }
    return null;
  }
}

/// Returns `true` if the center of a pattern is lighter than the ring around it.
bool _isLight(GrayView gray, ImagePoint center, double moduleSize) {
  final (:x, :y) = center;
  final distance = 2 * moduleSize;
  final ring = [(distance, 0.0), (-distance, 0.0), (0.0, distance), (0.0, -distance)];
  return ring.fold(0.0, (sum, offset) => sum + gray.at(x + offset.$1, y + offset.$2)) / 4 < gray.at(x, y);
}

CompactQrResult _scaled(CompactQrResult result, double scale) => .new(
  text: result.text,
  format: result.format,
  name: result.name,
  width: result.width,
  height: result.height,
  ecc: result.ecc,
  corners: [for (final (:x, :y) in result.corners) (x: x * scale, y: y * scale)],
);

/// Returns `true` if [point] is in the area with the four [corners].
bool _isInside(List<ImagePoint> corners, ImagePoint point) {
  final sides = [
    for (var i = 0; i < 4; i++)
      if ((corners[i], corners[(i + 1) % 4]) case (final a, final b))
        (b.x - a.x) * (point.y - a.y) - (b.y - a.y) * (point.x - a.x) > 0,
  ];
  return sides.every((isRight) => isRight == sides.first);
}
