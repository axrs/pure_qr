import 'package:pure_codes/src/aruco/aruco_tables.dart';
import 'package:pure_codes/src/code_format.dart';

/// The kinds of ArUco marker: the first 50 markers of three dictionaries of OpenCV.
///
/// A marker has a number and no text. A program for augmented reality or for a robot uses its number and its corners.
enum ArucoFormat implements CodeFormat {
  /// The markers 0 to 49 of `DICT_4X4`. They have the largest cells, but the decoder cannot repair them.
  aruco4x4(4, bytesPerMarker: 2, maxRepairs: 0),

  /// The markers 0 to 49 of `DICT_5X5`.
  aruco5x5(5, bytesPerMarker: 4, maxRepairs: 2),

  /// The markers 0 to 49 of `DICT_6X6`. They have the smallest cells and the fewest wrong reads.
  aruco6x6(6, bytesPerMarker: 5, maxRepairs: 4);

  const ArucoFormat(this.cells, {required this._bytesPerMarker, required this.maxRepairs});

  /// The number of markers of each kind.
  static const markerCount = 50;

  /// The number of cells on a side, without the dark border.
  final int cells;

  /// The largest number of wrong cells that the decoder repairs.
  ///
  /// The dictionaries permit more. But then a dark square with a different content is a marker too frequently.
  final int maxRepairs;

  final int _bytesPerMarker;
}

/// The cells of the markers of each kind.
extension ArucoMarkers on ArucoFormat {
  List<int> get _bytes => switch (this) {
    .aruco4x4 => kAruco4x4,
    .aruco5x5 => kAruco5x5,
    .aruco6x6 => kAruco6x6,
  };

  /// Returns the cells of the marker [id], row by row, with `true` for dark.
  List<bool> markerOf(int id) {
    final start = id * _bytesPerMarker;
    final count = cells * cells;
    return [
      for (var i = 0; i < count; i++)
        if (count - i ~/ 8 * 8 case final rest)
          (_bytes[start + i ~/ 8] >> ((rest < 8 ? rest : 8) - 1 - i % 8)) & 1 == 0,
    ];
  }
}
