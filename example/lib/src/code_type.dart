import 'package:pure_codes/pure_codes.dart' as codes;

/// The groups of the kinds of code, with their names.
enum CodeGroup {
  /// The codes of pure_qr.
  qr('QR codes'),

  /// The barcodes of pure_codes.
  barcode('Barcodes'),

  /// The 2D codes of pure_codes that have a text.
  matrix('2D codes'),

  /// The markers of pure_codes that have only a number.
  marker('Markers for cameras');

  const CodeGroup(this.label);

  /// The name for the user.
  final String label;
}

/// A kind of code that the app can create and scan.
enum CodeType {
  /// A QR code.
  qr('QR code', CodeGroup.qr, 'https://example.com'),

  /// A Micro QR code.
  microQr('Micro QR', CodeGroup.qr, 'LOT-4711'),

  /// A rectangular Micro QR code.
  rmqr('rMQR', CodeGroup.qr, 'https://example.com/p/4711'),

  /// See [codes.BarcodeFormat.ean13].
  ean13('EAN-13', CodeGroup.barcode, '4006381333931', format: codes.CodeFormat.ean13),

  /// See [codes.BarcodeFormat.ean8].
  ean8('EAN-8', CodeGroup.barcode, '96385074', format: codes.CodeFormat.ean8),

  /// See [codes.BarcodeFormat.upcA].
  upcA('UPC-A', CodeGroup.barcode, '036000291452', format: codes.CodeFormat.upcA),

  /// See [codes.BarcodeFormat.upcE].
  upcE('UPC-E', CodeGroup.barcode, '04252614', format: codes.CodeFormat.upcE),

  /// See [codes.BarcodeFormat.code128].
  code128('Code 128', CodeGroup.barcode, '1Z999AA10123456784', format: codes.CodeFormat.code128),

  /// See [codes.BarcodeFormat.gs1128].
  gs1128('GS1-128', CodeGroup.barcode, '010950600013435210ABC', format: codes.CodeFormat.gs1128),

  /// See [codes.BarcodeFormat.code39].
  code39('Code 39', CodeGroup.barcode, 'PART-4711', format: codes.CodeFormat.code39),

  /// See [codes.BarcodeFormat.code93].
  code93('Code 93', CodeGroup.barcode, 'Part 4711/b', format: codes.CodeFormat.code93),

  /// See [codes.BarcodeFormat.itf14].
  itf14('ITF-14', CodeGroup.barcode, '15400141288763', format: codes.CodeFormat.itf14),

  /// See [codes.BarcodeFormat.itf].
  itf('Interleaved 2 of 5', CodeGroup.barcode, '47110815', format: codes.CodeFormat.itf),

  /// See [codes.BarcodeFormat.codabar].
  codabar('Codabar', CodeGroup.barcode, 'A40156B', format: codes.CodeFormat.codabar),

  /// See [codes.BarcodeFormat.dataBar].
  dataBar('GS1 DataBar', CodeGroup.barcode, '20012345678909', format: codes.CodeFormat.dataBar),

  /// See [codes.BarcodeFormat.dataBarStacked].
  dataBarStacked('DataBar Stacked', CodeGroup.barcode, '20012345678909', format: codes.CodeFormat.dataBarStacked),

  /// See [codes.BarcodeFormat.dataBarExpanded].
  dataBarExpanded(
    'DataBar Expanded',
    CodeGroup.barcode,
    '01900123456789083103001750',
    format: codes.CodeFormat.dataBarExpanded,
  ),

  /// See [codes.BarcodeFormat.dataBarExpandedStacked].
  dataBarExpandedStacked(
    'DataBar Expanded Stacked',
    CodeGroup.barcode,
    '01900123456789083103001750',
    format: codes.CodeFormat.dataBarExpandedStacked,
  ),

  /// See [codes.BarcodeFormat.pharmacode].
  pharmacode('Pharmacode', CodeGroup.barcode, '123456', format: codes.CodeFormat.pharmacode),

  /// See [codes.MatrixFormat.dataMatrix].
  dataMatrix('Data Matrix', CodeGroup.matrix, 'LOT 4711 / 2026-12', format: codes.CodeFormat.dataMatrix),

  /// See [codes.MatrixFormat.pdf417].
  pdf417('PDF417', CodeGroup.matrix, 'M1DESMARAIS/LUC EABC123 YULFRAAC', format: codes.CodeFormat.pdf417),

  /// See [codes.MatrixFormat.aztec].
  aztec('Aztec', CodeGroup.matrix, 'https://example.com/ticket', format: codes.CodeFormat.aztec),

  /// See [codes.MatrixFormat.maxiCode].
  maxiCode('MaxiCode', CodeGroup.matrix, 'Parcel 4711 to Berlin', format: codes.CodeFormat.maxiCode),

  /// See [codes.MatrixFormat.ring].
  ring('Ring Code', CodeGroup.matrix, 'https://example.com', format: codes.CodeFormat.ring),

  /// See [codes.ArucoFormat.aruco4x4].
  aruco4x4('ArUco 4×4', CodeGroup.marker, '7', format: codes.CodeFormat.aruco4x4),

  /// See [codes.ArucoFormat.aruco5x5].
  aruco5x5('ArUco 5×5', CodeGroup.marker, '7', format: codes.CodeFormat.aruco5x5),

  /// See [codes.ArucoFormat.aruco6x6].
  aruco6x6('ArUco 6×6', CodeGroup.marker, '7', format: codes.CodeFormat.aruco6x6),

  /// See [codes.ArucoFormat.aprilTag36h11].
  aprilTag36h11('AprilTag 36h11', CodeGroup.marker, '7', format: codes.CodeFormat.aprilTag36h11),

  /// See [codes.ArucoFormat.aprilTag25h9].
  aprilTag25h9('AprilTag 25h9', CodeGroup.marker, '7', format: codes.CodeFormat.aprilTag25h9),

  /// See [codes.ArucoFormat.aprilTag16h5].
  aprilTag16h5('AprilTag 16h5', CodeGroup.marker, '7', format: codes.CodeFormat.aprilTag16h5);

  const CodeType(this.label, this.group, this.sample, {this.format});

  /// The name for the user.
  final String label;

  /// The group in the lists of the app.
  final CodeGroup group;

  /// A text that the code can hold.
  final String sample;

  /// The kind in pure_codes, or `null` for a code of pure_qr.
  final codes.CodeFormat? format;

  /// Returns the kinds of [group].
  static List<CodeType> of(CodeGroup group) => [
    for (final type in values)
      if (type.group == group) type,
  ];
}
