import 'package:pure_codes/src/aruco/aruco_format.dart';
import 'package:pure_codes/src/aruco/aruco_symbol.dart';
import 'package:pure_codes/src/core/bitmap.dart';
import 'package:pure_codes/src/core/result.dart';

/// Creates the ArUco marker with the number [id], from 0 to 49.
///
/// The result is a [CodeFailure] with [CodeFailureReason.invalidOptions] if there is no marker with this number.
CodeResult<ArucoSymbol> encodeAruco({required int id, required ArucoFormat format}) {
  if (id < 0 || id >= ArucoFormat.markerCount) {
    return CodeFailure(.invalidOptions, 'id is $id, but it must be from 0 to ${ArucoFormat.markerCount - 1}');
  }
  final (cells, marker) = (format.cells, format.markerOf(id));
  bool isDarkAt(int x, int y) => x < 0 || y < 0 || x >= cells || y >= cells || marker[y * cells + x];
  final side = cells + 2;
  return CodeSuccess(
    ArucoSymbol(
      Bitmap(width: side, height: side)
        ..rectFn(c: (x: 0, y: 0), size: (width: side, height: side), fn: (p, _) => isDarkAt(p.x - 1, p.y - 1)),
    ),
  );
}
