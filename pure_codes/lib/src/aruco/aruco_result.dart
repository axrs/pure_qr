import 'package:pure_codes/src/aruco/aruco_format.dart';
import 'package:pure_codes/src/core/image_point.dart';
import 'package:pure_codes/src/scanned_code.dart';

/// An ArUco marker or an AprilTag that a decoder read.
final class ArucoResult implements ScannedCode {
  /// Creates a result.
  const ArucoResult({required this.id, required this.format, required this.corners, required this.repairedCells});

  /// The number of the marker.
  final int id;

  /// The kind of marker.
  @override
  final ArucoFormat format;

  /// The corners of the dark border in the image: top left, top right, bottom right and bottom left of the marker.
  ///
  /// With them and the size of the marker, a program can calculate the position of the camera.
  @override
  final List<ImagePoint> corners;

  /// The number of cells that had the wrong color.
  final int repairedCells;

  /// The number of the marker as text.
  @override
  String get text => '$id';

  @override
  String toString() => 'ArucoResult(${format.name}, $id)';
}
