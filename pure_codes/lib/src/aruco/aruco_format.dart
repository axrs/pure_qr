import 'package:pure_codes/src/aruco/april_tag_tables.dart';
import 'package:pure_codes/src/aruco/aruco_tables.dart';
import 'package:pure_codes/src/code_format.dart';

/// The kinds of marker: the first 50 ArUco markers of three dictionaries of OpenCV, and three families of AprilTag.
///
/// A marker has a number and no text. A program for augmented reality or for a robot uses its number and its corners.
enum ArucoFormat implements CodeFormat {
  /// The markers 0 to 49 of `DICT_4X4`. They have the largest cells, but the decoder cannot repair them.
  aruco4x4(4, maxRepairs: 0),

  /// The markers 0 to 49 of `DICT_5X5`.
  aruco5x5(5, maxRepairs: 2),

  /// The markers 0 to 49 of `DICT_6X6`. They have the smallest cells and the fewest wrong reads.
  aruco6x6(6, maxRepairs: 4),

  /// The AprilTags 0 to 586 of the family `tag36h11`, which is the most frequent one for robots.
  aprilTag36h11(6, maxRepairs: 3, count: 587),

  /// The AprilTags 0 to 34 of the family `tag25h9`.
  aprilTag25h9(5, maxRepairs: 2, count: 35),

  /// The AprilTags 0 to 29 of the family `tag16h5`. The decoder cannot repair them.
  aprilTag16h5(4, maxRepairs: 0, count: 30);

  const ArucoFormat(this.cells, {required this.maxRepairs, this.count = markerCount});

  /// The number of markers of each kind of ArUco marker. An AprilTag has a different [count].
  static const markerCount = 50;

  /// The number of cells on a side, without the dark border.
  final int cells;

  /// The largest number of wrong cells that the decoder repairs.
  ///
  /// The dictionaries permit more. But then a dark square with a different content is a marker too frequently.
  final int maxRepairs;

  /// The number of markers of this kind. The numbers of the markers start at 0.
  final int count;
}

/// The cells of the markers of each kind.
extension ArucoMarkers on ArucoFormat {
  /// Returns the cells of the marker [id], row by row, with `true` for dark.
  List<bool> markerOf(int id) => switch (this) {
    .aruco4x4 => _cellsOf(kAruco4x4, id),
    .aruco5x5 => _cellsOf(kAruco5x5, id),
    .aruco6x6 => _cellsOf(kAruco6x6, id),
    .aprilTag36h11 => _tagCellsOf(kAprilTag36h11, id),
    .aprilTag25h9 => _tagCellsOf(kAprilTag25h9, id),
    .aprilTag16h5 => _tagCellsOf(kAprilTag16h5, id),
  };

  List<bool> _cellsOf(List<int> bytes, int id) {
    final total = cells * cells;
    final start = id * ((total + 7) ~/ 8);
    return [
      for (var i = 0; i < total; i++)
        if (total - i ~/ 8 * 8 case final rest) (bytes[start + i ~/ 8] >> ((rest < 8 ? rest : 8) - 1 - i % 8)) & 1 == 0,
    ];
  }

  List<bool> _tagCellsOf(String digits, int id) {
    final total = cells * cells;
    final length = (total + 3) ~/ 4;
    final tag = digits.substring(id * length, (id + 1) * length);
    final bits = [
      for (final digit in tag.split(''))
        for (var bit = 3; bit >= 0; bit--) (int.parse(digit, radix: 16) >> bit) & 1 == 0,
    ];
    return bits.sublist(bits.length - total);
  }
}
