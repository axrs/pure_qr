import 'package:pure_qr/src/code_frame.dart';
import 'package:pure_qr/src/image_point.dart';

/// The side of a cell of the index, in pixels of the image.
const _cellSize = 64.0;

/// The frames of the codes that a scan found, in a grid of square cells.
///
/// A check of a point only compares the frames in the cell of the point. Thus the time of a check does not increase
/// with the number of codes.
final class FrameIndex {
  /// The frames that touch each cell. The key is the column and the row of the cell.
  final Map<(int, int), List<CodeFrame>> _cells = {};

  /// Adds [frame] to each cell that its bounds touch.
  void add(CodeFrame frame) {
    final bounds = frame.bounds;
    for (var row = _indexOf(bounds.minY); row <= _indexOf(bounds.maxY); row++) {
      for (var column = _indexOf(bounds.minX); column <= _indexOf(bounds.maxX); column++) {
        (_cells[(column, row)] ??= []).add(frame);
      }
    }
  }

  /// Returns `true` if [point] is in one of the frames.
  bool contains(ImagePoint point) {
    final frames = _cells[(_indexOf(point.x), _indexOf(point.y))];
    return frames != null && frames.any((frame) => frame.contains(point));
  }

  int _indexOf(double position) => (position / _cellSize).floor();
}
