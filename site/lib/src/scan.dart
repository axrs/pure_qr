import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_codes/pure_codes.dart' as codes;
import 'package:pure_qr/pure_qr.dart';

/// The kinds of code that a person can switch on for the camera.
enum ScanGroup {
  /// The usual QR codes.
  qr('QR'),

  /// All the barcodes that have a check.
  barcode('Barcodes', minReads: 2),

  /// Aztec, Data Matrix, PDF417 and MaxiCode.
  matrix('Aztec, Data Matrix, PDF417'),

  /// Micro QR and rMQR.
  compact('Micro QR'),

  /// The Ring Code.
  ring('Ring Code'),

  /// ArUco markers and AprilTags.
  marker('Markers', minReads: 2);

  const ScanGroup(this.label, {this.minReads = 1});

  /// The name on the page.
  final String label;

  /// The number of frames that must have a code before the list shows it.
  ///
  /// A barcode and a marker have only a short check, so noise in one frame can look like one.
  final int minReads;

  /// The groups that are on when the page opens.
  static const Set<ScanGroup> defaults = {qr, barcode};
}

/// The names of the kinds of code of pure_codes.
final Map<codes.CodeFormat, String> _names = {
  codes.CodeFormat.code128: 'Code 128',
  codes.CodeFormat.gs1128: 'GS1-128',
  codes.CodeFormat.ean13: 'EAN-13',
  codes.CodeFormat.ean8: 'EAN-8',
  codes.CodeFormat.upcA: 'UPC-A',
  codes.CodeFormat.upcE: 'UPC-E',
  codes.CodeFormat.code39: 'Code 39',
  codes.CodeFormat.code93: 'Code 93',
  codes.CodeFormat.itf14: 'ITF-14',
  codes.CodeFormat.itf: 'Interleaved 2 of 5',
  codes.CodeFormat.codabar: 'Codabar',
  codes.CodeFormat.dataBar: 'GS1 DataBar',
  codes.CodeFormat.dataBarExpanded: 'DataBar Expanded',
  codes.CodeFormat.dataBarStacked: 'DataBar Stacked',
  codes.CodeFormat.dataBarExpandedStacked: 'DataBar Expanded Stacked',
  codes.CodeFormat.aztec: 'Aztec',
  codes.CodeFormat.dataMatrix: 'Data Matrix',
  codes.CodeFormat.pdf417: 'PDF417',
  codes.CodeFormat.maxiCode: 'MaxiCode',
  codes.CodeFormat.ring: 'Ring Code',
  codes.CodeFormat.aruco4x4: 'ArUco 4×4',
  codes.CodeFormat.aruco5x5: 'ArUco 5×5',
  codes.CodeFormat.aruco6x6: 'ArUco 6×6',
  codes.CodeFormat.aprilTag36h11: 'AprilTag 36h11',
  codes.CodeFormat.aprilTag25h9: 'AprilTag 25h9',
  codes.CodeFormat.aprilTag16h5: 'AprilTag 16h5',
};

const _formats = <ScanGroup, Set<codes.CodeFormat>>{
  ScanGroup.barcode: codes.CodeFormat.barcodes,
  ScanGroup.matrix: {
    codes.CodeFormat.aztec,
    codes.CodeFormat.dataMatrix,
    codes.CodeFormat.pdf417,
    codes.CodeFormat.maxiCode,
  },
  ScanGroup.ring: {codes.CodeFormat.ring},
  ScanGroup.marker: {...codes.CodeFormat.arucoMarkers, ...codes.CodeFormat.aprilTags},
};

/// Returns the group of a kind of pure_codes, or `null` if the page does not look for it.
ScanGroup? groupOf(codes.CodeFormat format) =>
    _formats.entries.where((entry) => entry.value.contains(format)).firstOrNull?.key;

/// Returns the name of a kind of pure_codes on the page.
String nameOf(codes.CodeFormat format) => _names[format] ?? format.name;

/// A code in one frame of the camera.
final class ScanHit {
  /// Creates a hit.
  const ScanHit({required this.group, required this.kind, required this.text, required this.corners});

  /// Creates a hit from a map of [toJson].
  ScanHit.fromJson(Map<String, Object?> json)
    : group = ScanGroup.values.byName(json['group']! as String),
      kind = json['kind']! as String,
      text = json['text']! as String,
      corners = [
        for (final corner in json['corners']! as List<Object?>)
          if (corner case [final num x, final num y]) (x: x.toDouble(), y: y.toDouble()),
      ];

  /// The group of the kind.
  final ScanGroup group;

  /// The name of the kind of code, for example `EAN-13`.
  final String kind;

  /// The text of the code, or the number of a marker.
  final String text;

  /// The corners in the frame, in pixels, in the order of an outline.
  final List<({double x, double y})> corners;

  /// The same value for each read of this code.
  String get key => '$kind:$text';

  /// Returns a map for `jsonEncode`.
  Map<String, Object?> toJson() => {
    'group': group.name,
    'kind': kind,
    'text': text,
    'corners': [
      for (final (:x, :y) in corners) [x, y],
    ],
  };
}

/// Returns [hits] as one text, to send them from the worker to the page.
String encodeHits(List<ScanHit> hits) => jsonEncode(hits);

/// Returns the hits of a text of [encodeHits].
List<ScanHit> decodeHits(String text) => [
  for (final json in jsonDecode(text) as List<Object?>) ScanHit.fromJson(json! as Map<String, Object?>),
];

/// Finds the codes of [groups] in a frame with 4 bytes for each pixel, as a canvas gives it.
List<ScanHit> scanFrame(Uint8List rgba, {required int width, required int height, required Set<ScanGroup> groups}) {
  final image = QrImage(width: width, height: height, data: rgba, format: ImageFormat.rgba);
  final formats = {for (final group in groups) ...?_formats[group]};
  return [
    if (groups.contains(ScanGroup.qr))
      for (final code in QrDecoder.decode(image).valueOrNull ?? const <QrDecodeResult>[])
        ScanHit(group: ScanGroup.qr, kind: 'QR code', text: code.text, corners: _outlineOf(code)),
    if (groups.contains(ScanGroup.compact))
      for (final code in CompactQrDecoder.decode(image).valueOrNull ?? const <CompactQrResult>[])
        ScanHit(
          group: ScanGroup.compact,
          kind: code.format == CompactQrFormat.micro ? 'Micro QR' : 'rMQR',
          text: code.text,
          corners: code.corners,
        ),
    if (formats.isNotEmpty) ..._othersOf(rgba, width: width, height: height, formats: formats),
  ];
}

Iterable<ScanHit> _othersOf(
  Uint8List rgba, {
  required int width,
  required int height,
  required Set<codes.CodeFormat> formats,
}) sync* {
  final image = codes.CodeImage(width: width, height: height, data: rgba, format: codes.ImageFormat.rgba);
  final found = codes.CodeDecoder.decode(image, formats: formats).valueOrNull ?? const <codes.ScannedCode>[];
  for (final code in found) {
    yield ScanHit(
      group: groupOf(code.format) ?? ScanGroup.matrix,
      kind: nameOf(code.format),
      text: code.text,
      corners: code.corners,
    );
  }
}

/// Returns the corners of a QR code, from the centers of its three finder patterns, as `QrDecodeResult.bounds` does.
///
/// The other point of a result can be the center of an alignment pattern or the fourth corner, so it is not useful here.
List<({double x, double y})> _outlineOf(QrDecodeResult code) {
  final QrDecodeResult(:bounds, :points, :size) = code;
  if (points.length < 4) {
    return [
      (x: bounds.minX, y: bounds.minY),
      (x: bounds.maxX, y: bounds.minY),
      (x: bounds.maxX, y: bounds.maxY),
      (x: bounds.minX, y: bounds.maxY),
    ];
  }
  final [topLeft, topRight, _, bottomLeft] = points.take(4).toList();
  // The center of a finder pattern is 3.5 modules from the edges of the code.
  double at(double start, double right, double down, {required int column, required int row}) =>
      start + ((right - start) * (column - 3.5) + (down - start) * (row - 3.5)) / (size - 7);
  return [
    for (final (column, row) in [(0, 0), (size, 0), (size, size), (0, size)])
      (
        x: at(topLeft.x, topRight.x, bottomLeft.x, column: column, row: row),
        y: at(topLeft.y, topRight.y, bottomLeft.y, column: column, row: row),
      ),
  ];
}

/// The codes that the camera saw, one for each kind and text.
final class ScanLog {
  final Map<String, int> _reads = {};
  final List<ScanHit> _codes = [];

  /// The codes of the list, the first one that the camera saw at the end.
  List<ScanHit> get codes => _codes.reversed.toList();

  /// Adds the [hits] of one frame, and returns the codes that are new in the list.
  List<ScanHit> add(List<ScanHit> hits) {
    final added = <ScanHit>[];
    for (final hit in {for (final hit in hits) hit.key: hit}.values) {
      final reads = _reads[hit.key] = (_reads[hit.key] ?? 0) + 1;
      if (reads == hit.group.minReads) added.add(hit);
    }
    _codes.addAll(added);
    return added;
  }

  /// Removes all the codes.
  void clear() {
    _reads.clear();
    _codes.clear();
  }
}

/// Returns the address if [text] is a link to a web page, or `null`.
///
/// A code can have any text, so the page must not make a link of `javascript:` and other schemes.
String? linkOf(String text) {
  final uri = Uri.tryParse(text.trim());
  if (uri == null || !(uri.isScheme('http') || uri.isScheme('https')) || uri.host.isEmpty) return null;
  return uri.toString();
}

/// Returns the size of the frame to decode for a video of [width] x [height] pixels.
///
/// The longest side has a maximum of [maxSide] pixels, because the time increases with the number of pixels.
({int width, int height}) frameSizeOf(int width, int height, {int maxSide = 1280}) {
  final scale = math.min(1, maxSide / math.max(width, height));
  return (width: (width * scale).round(), height: (height * scale).round());
}
