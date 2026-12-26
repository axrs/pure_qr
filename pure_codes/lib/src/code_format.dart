import 'package:pure_codes/src/aruco/aruco_format.dart';
import 'package:pure_codes/src/barcode/barcode_format.dart';

/// A kind of code that `CodeDecoder` can look for.
///
/// Look only for the kinds that you need. This removes a cause of wrong reads. A scan is also much faster without the Ring
/// Code, or without all the barcodes. The barcodes share one search, so a scan with fewer of them needs almost the same
/// time.
abstract interface class CodeFormat implements Enum {
  /// See [BarcodeFormat.code128].
  static const CodeFormat code128 = BarcodeFormat.code128;

  /// See [BarcodeFormat.gs1128].
  static const CodeFormat gs1128 = BarcodeFormat.gs1128;

  /// See [BarcodeFormat.ean13].
  static const CodeFormat ean13 = BarcodeFormat.ean13;

  /// See [BarcodeFormat.ean8].
  static const CodeFormat ean8 = BarcodeFormat.ean8;

  /// See [BarcodeFormat.upcA].
  static const CodeFormat upcA = BarcodeFormat.upcA;

  /// See [BarcodeFormat.upcE].
  static const CodeFormat upcE = BarcodeFormat.upcE;

  /// See [BarcodeFormat.code39].
  static const CodeFormat code39 = BarcodeFormat.code39;

  /// See [BarcodeFormat.code93].
  static const CodeFormat code93 = BarcodeFormat.code93;

  /// See [BarcodeFormat.itf14].
  static const CodeFormat itf14 = BarcodeFormat.itf14;

  /// See [BarcodeFormat.itf].
  static const CodeFormat itf = BarcodeFormat.itf;

  /// See [BarcodeFormat.codabar].
  static const CodeFormat codabar = BarcodeFormat.codabar;

  /// See [BarcodeFormat.dataBar].
  static const CodeFormat dataBar = BarcodeFormat.dataBar;

  /// See [BarcodeFormat.dataBarExpanded].
  static const CodeFormat dataBarExpanded = BarcodeFormat.dataBarExpanded;

  /// See [BarcodeFormat.dataBarStacked].
  static const CodeFormat dataBarStacked = BarcodeFormat.dataBarStacked;

  /// See [BarcodeFormat.dataBarExpandedStacked].
  static const CodeFormat dataBarExpandedStacked = BarcodeFormat.dataBarExpandedStacked;

  /// See [BarcodeFormat.pharmacode]. It is not in [barcodes] and not in [all].
  static const CodeFormat pharmacode = BarcodeFormat.pharmacode;

  /// See [MatrixFormat.ring].
  static const CodeFormat ring = MatrixFormat.ring;

  /// See [MatrixFormat.aztec].
  static const CodeFormat aztec = MatrixFormat.aztec;

  /// See [MatrixFormat.dataMatrix].
  static const CodeFormat dataMatrix = MatrixFormat.dataMatrix;

  /// See [MatrixFormat.pdf417].
  static const CodeFormat pdf417 = MatrixFormat.pdf417;

  /// See [MatrixFormat.maxiCode].
  static const CodeFormat maxiCode = MatrixFormat.maxiCode;

  /// See [ArucoFormat.aruco4x4].
  static const CodeFormat aruco4x4 = ArucoFormat.aruco4x4;

  /// See [ArucoFormat.aruco5x5].
  static const CodeFormat aruco5x5 = ArucoFormat.aruco5x5;

  /// See [ArucoFormat.aruco6x6].
  static const CodeFormat aruco6x6 = ArucoFormat.aruco6x6;

  /// See [ArucoFormat.aprilTag36h11].
  static const CodeFormat aprilTag36h11 = ArucoFormat.aprilTag36h11;

  /// See [ArucoFormat.aprilTag25h9].
  static const CodeFormat aprilTag25h9 = ArucoFormat.aprilTag25h9;

  /// See [ArucoFormat.aprilTag16h5].
  static const CodeFormat aprilTag16h5 = ArucoFormat.aprilTag16h5;

  /// All the ArUco markers, without the AprilTags.
  static const Set<CodeFormat> arucoMarkers = {aruco4x4, aruco5x5, aruco6x6};

  /// All the AprilTags.
  static const Set<CodeFormat> aprilTags = {aprilTag36h11, aprilTag25h9, aprilTag16h5};

  /// All the barcodes, without [pharmacode].
  static const Set<CodeFormat> barcodes = BarcodeFormat.defaults;

  /// All the kinds, without [pharmacode]. A later version of the package can have more of them.
  ///
  /// A Pharmacode has no check, so other printed lines can look like one. Add it with `{...CodeFormat.all, .pharmacode}`.
  static const Set<CodeFormat> all = {...BarcodeFormat.defaults, ...MatrixFormat.values, ...ArucoFormat.values};

  /// Returns the kinds of [all] that are not [disabled].
  static Set<CodeFormat> allExcept(Set<CodeFormat> disabled) => all.difference(disabled);
}

/// The kinds of 2D code that have a text.
enum MatrixFormat implements CodeFormat {
  /// The Ring Code, an experimental code of this package.
  ring,

  /// The Aztec code, from the standard ISO/IEC 24778.
  aztec,

  /// The Data Matrix, from the standard ISO/IEC 16022.
  dataMatrix,

  /// The PDF417, from the standard ISO/IEC 15438.
  pdf417,

  /// The MaxiCode, from the standard ISO/IEC 16023.
  maxiCode,
}
