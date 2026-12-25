import 'package:pure_codes/src/aruco/aruco_format.dart';
import 'package:pure_codes/src/aruco/aruco_result.dart';
import 'package:pure_codes/src/aruco/marker_reader.dart';
import 'package:pure_codes/src/core/gray_view.dart';
import 'package:pure_codes/src/core/image.dart';
import 'package:pure_codes/src/core/image_point.dart';
import 'package:pure_codes/src/core/measured_image.dart';
import 'package:pure_codes/src/core/pyramid.dart';
import 'package:pure_codes/src/core/quad.dart';
import 'package:pure_codes/src/core/region.dart';
import 'package:pure_codes/src/core/ring_frame.dart';

/// The smallest side of the region of a marker, in pixels.
const _minMarkerSide = 10;

/// The largest number of regions that the scanner examines in one form of the image.
const _maxRegions = 600;

/// Finds the ArUco markers of one image.
final class ArucoScanner {
  /// Creates a scanner that finds only the [formats].
  ArucoScanner(this.formats);

  /// The kinds of marker to look for.
  final Set<ArucoFormat> formats;

  /// The corners of the markers that the scanner found, in the pixels of the image.
  final List<Quad> _found = [];

  /// Finds the markers one after the other. The scanner looks for the next marker only when the caller needs it.
  ///
  /// The scanner uses a smaller copy of the image only if the copy before it has no marker.
  Iterable<ArucoResult> scan(CodeImage image) sync* {
    if (formats.isEmpty) return;
    final original = MeasuredImage.of(image);
    for (final (image: copy, :scale) in pyramidOf(original.gray)) {
      final measured = scale == 1 ? original : MeasuredImage.of(copy);
      final (bitmap, gray) = (measured.toBitmap(), GrayView(copy));
      for (final region in findRegions(bitmap, minSide: _minMarkerSide, limit: _maxRegions)) {
        if (!region.isDark) continue;
        final quad = quadOf(outlineOf(region));
        if (quad == null || _isInMarker(middleOf(quad), scale: scale)) continue;
        final frame = RingEdges(quad, isDark: true, bitmap: bitmap, gray: gray).straight;
        if (frame == null) continue;
        final match = readMarker(frame, gray, formats: formats);
        if (match != null) yield _resultOf(match, frame.corners, scale: scale);
      }
      if (_found.isNotEmpty) return;
    }
  }

  bool _isInMarker(ImagePoint point, {required int scale}) =>
      _found.any((marker) => isInQuad(marker, (x: point.x * scale, y: point.y * scale)));

  ArucoResult _resultOf(MarkerMatch match, Quad corners, {required int scale}) {
    final upright = [
      for (var i = 0; i < 4; i++)
        if (corners[(i + match.turns) % 4] case (:final x, :final y)) (x: x * scale, y: y * scale),
    ];
    _found.add(upright);
    return ArucoResult(id: match.id, format: match.format, corners: upright, repairedCells: match.repairs);
  }
}
