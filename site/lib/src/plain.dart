import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_codes/pure_codes.dart' as codes;
import 'package:pure_qr/pure_qr.dart';

import 'scan.dart';

/// The height of the bars of a barcode, in modules.
const _barHeight = 50;

/// The width of the image that [PlainCode.isReadable] decodes, in pixels.
const _checkWidth = 600;

/// The groups of the kinds of code that the page makes with no style.
enum PlainGroup {
  /// The barcodes on products, parcels and medicines.
  barcode('Barcodes'),

  /// The 2D codes that have a text.
  matrix('2D codes'),

  /// The small forms of the QR code.
  compact('Micro QR'),

  /// The markers that have only a number.
  marker('Markers for cameras');

  const PlainGroup(this.label);

  /// The name on the page.
  final String label;
}

/// A kind of code that the page makes with no style.
enum PlainKind {
  /// See [codes.BarcodeFormat.ean13].
  ean13(PlainGroup.barcode, '4006381333931', '12 or 13 digits', codes.CodeFormat.ean13),

  /// See [codes.BarcodeFormat.ean8].
  ean8(PlainGroup.barcode, '96385074', '7 or 8 digits', codes.CodeFormat.ean8),

  /// See [codes.BarcodeFormat.upcA].
  upcA(PlainGroup.barcode, '036000291452', '11 or 12 digits', codes.CodeFormat.upcA),

  /// See [codes.BarcodeFormat.upcE].
  upcE(PlainGroup.barcode, '04252614', '7 or 8 digits, the first is 0 or 1', codes.CodeFormat.upcE),

  /// See [codes.BarcodeFormat.code128].
  code128(PlainGroup.barcode, '1Z999AA10123456784', 'Letters, digits and signs', codes.CodeFormat.code128),

  /// See [codes.BarcodeFormat.gs1128].
  gs1128(PlainGroup.barcode, '010950600013435210ABC', 'GS1 data, with no brackets', codes.CodeFormat.gs1128),

  /// See [codes.BarcodeFormat.code39].
  code39(PlainGroup.barcode, 'PART-4711', r'Capital letters, digits and - . $ / + %', codes.CodeFormat.code39),

  /// See [codes.BarcodeFormat.code93].
  code93(PlainGroup.barcode, 'Part 4711/b', 'Letters, digits and signs', codes.CodeFormat.code93),

  /// See [codes.BarcodeFormat.itf14].
  itf14(PlainGroup.barcode, '15400141288763', '13 or 14 digits', codes.CodeFormat.itf14),

  /// See [codes.BarcodeFormat.itf].
  itf(PlainGroup.barcode, '47110815', 'An even number of digits', codes.CodeFormat.itf),

  /// See [codes.BarcodeFormat.codabar].
  codabar(PlainGroup.barcode, 'A40156B', r'Digits and - $ : / . +, between two of A B C D', codes.CodeFormat.codabar),

  /// See [codes.BarcodeFormat.dataBar].
  dataBar(PlainGroup.barcode, '20012345678909', '13 or 14 digits', codes.CodeFormat.dataBar),

  /// See [codes.BarcodeFormat.dataBarStacked].
  dataBarStacked(PlainGroup.barcode, '20012345678909', '13 or 14 digits', codes.CodeFormat.dataBarStacked),

  /// See [codes.BarcodeFormat.dataBarExpanded].
  dataBarExpanded(
    PlainGroup.barcode,
    '01900123456789083103001750',
    'GS1 data, with no brackets',
    codes.CodeFormat.dataBarExpanded,
  ),

  /// See [codes.BarcodeFormat.dataBarExpandedStacked].
  dataBarExpandedStacked(
    PlainGroup.barcode,
    '01900123456789083103001750',
    'GS1 data, with no brackets',
    codes.CodeFormat.dataBarExpandedStacked,
  ),

  /// See [codes.BarcodeFormat.pharmacode].
  pharmacode(PlainGroup.barcode, '123456', 'A number from 3 to 131070', codes.CodeFormat.pharmacode),

  /// See [codes.MatrixFormat.dataMatrix].
  dataMatrix(PlainGroup.matrix, 'LOT 4711 / 2026-12', 'Any text', codes.CodeFormat.dataMatrix),

  /// See [codes.MatrixFormat.pdf417].
  pdf417(PlainGroup.matrix, 'M1DESMARAIS/LUC EABC123 YULFRAAC', 'Any text', codes.CodeFormat.pdf417),

  /// See [codes.MatrixFormat.aztec].
  aztec(PlainGroup.matrix, 'https://example.com/ticket', 'Any text', codes.CodeFormat.aztec),

  /// See [codes.MatrixFormat.maxiCode].
  maxiCode(PlainGroup.matrix, 'Parcel 4711 to Berlin', 'A short text', codes.CodeFormat.maxiCode),

  /// See [codes.MatrixFormat.ring].
  ring(PlainGroup.matrix, 'https://example.com', 'Any text. Only pure_codes reads this code', codes.CodeFormat.ring),

  /// A Micro QR code.
  microQr(PlainGroup.compact, 'LOT-4711', 'A very short text', null),

  /// A rectangular Micro QR code.
  rmqr(PlainGroup.compact, 'https://example.com/p/4711', 'A short text', null),

  /// See [codes.ArucoFormat.aruco4x4].
  aruco4x4(PlainGroup.marker, '7', 'A number', codes.CodeFormat.aruco4x4),

  /// See [codes.ArucoFormat.aruco5x5].
  aruco5x5(PlainGroup.marker, '7', 'A number', codes.CodeFormat.aruco5x5),

  /// See [codes.ArucoFormat.aruco6x6].
  aruco6x6(PlainGroup.marker, '7', 'A number', codes.CodeFormat.aruco6x6),

  /// See [codes.ArucoFormat.aprilTag36h11].
  aprilTag36h11(PlainGroup.marker, '7', 'A number', codes.CodeFormat.aprilTag36h11),

  /// See [codes.ArucoFormat.aprilTag25h9].
  aprilTag25h9(PlainGroup.marker, '7', 'A number', codes.CodeFormat.aprilTag25h9),

  /// See [codes.ArucoFormat.aprilTag16h5].
  aprilTag16h5(PlainGroup.marker, '7', 'A number', codes.CodeFormat.aprilTag16h5);

  const PlainKind(this.group, this.sample, this.hint, this.format);

  /// The group on the page.
  final PlainGroup group;

  /// A text that the code can hold.
  final String sample;

  /// The text that the kind can hold, in words.
  final String hint;

  /// The kind in pure_codes, or `null` for a code of pure_qr.
  final codes.CodeFormat? format;

  /// The name on the page.
  String get label => switch (format) {
    final codes.CodeFormat format => nameOf(format),
    null => this == PlainKind.microQr ? 'Micro QR' : 'rMQR',
  };

  /// Returns the kinds of [group].
  static List<PlainKind> of(PlainGroup group) => values.where((kind) => kind.group == group).toList();
}

/// A code with no style, which the page can show, download and check.
final class PlainCode {
  const PlainCode._(this.kind, {required this.svg, required this._imageOf});

  /// The kind of code.
  final PlainKind kind;

  /// The code as SVG text.
  final String svg;

  /// Returns the pixels of the code, with a number of pixels for each module.
  final QrImage Function(int scale) _imageOf;

  /// Returns the pixels of the code, with a width of approximately [width] pixels.
  ///
  /// Each module has the same number of pixels, so the edges are sharp.
  QrImage toImage(int width) => _imageOf(math.max(1, width ~/ _imageOf(1).width));

  /// Returns the code as a PNG file with a width of approximately [width] pixels.
  Uint8List? toPng(int width) => QrPng.encode(toImage(width)).valueOrNull;

  /// Returns `true` if the decoder reads the code.
  bool get isReadable {
    final image = toImage(_checkWidth);
    if (kind.format case final format?) {
      final found = codes.CodeDecoder.decode(_codeImage(image), formats: {format}, stopAtFirst: true);
      return found.valueOrNull?.isNotEmpty ?? false;
    }
    return CompactQrDecoder.decode(image, stopAtFirst: true).valueOrNull?.isNotEmpty ?? false;
  }
}

/// Returns the code of a [kind] with [text], or the cause of the failure.
///
/// If [showText] is `true`, a barcode has its text below the bars.
({PlainCode? code, String? problem}) makePlain(PlainKind kind, String text, {bool showText = true}) {
  final value = text.trim();
  if (value.isEmpty) return (code: null, problem: 'Type a text to make a code.');
  return switch (kind.format) {
    final codes.BarcodeFormat format => _barcode(kind, format, value, showText: showText),
    final codes.ArucoFormat format => _marker(kind, format, value),
    codes.CodeFormat.dataMatrix => _made(codes.encodeDataMatrix(text: value), kind, (c) => (c.toSvg(), c.toImage)),
    codes.CodeFormat.pdf417 => _made(codes.encodePdf417(text: value), kind, (c) => (c.toSvg(), c.toImage)),
    codes.CodeFormat.aztec => _made(codes.encodeAztec(text: value), kind, (c) => (c.toSvg(), c.toImage)),
    codes.CodeFormat.maxiCode => _made(codes.encodeMaxiCode(text: value), kind, (c) => (c.toSvg(), c.toImage)),
    codes.CodeFormat.ring => _made(codes.encodeRing(text: value), kind, (c) => (c.toSvg(), c.toImage)),
    _ => _compact(kind, value),
  };
}

typedef _Made = ({PlainCode? code, String? problem});

_Made _barcode(PlainKind kind, codes.BarcodeFormat format, String text, {required bool showText}) {
  // The rows of a stacked code share the height, so a code with more rows needs more.
  final height = format == codes.BarcodeFormat.dataBarExpandedStacked ? 2 * _barHeight : _barHeight;
  return _made(
    codes.encodeBarcode(text: text, format: format),
    kind,
    (code) => (
      code.toSvg(height: height, showText: showText),
      ({int scale = 1}) => code.toImage(height: height, scale: scale, showText: showText),
    ),
  );
}

_Made _marker(PlainKind kind, codes.ArucoFormat format, String text) {
  final id = int.tryParse(text);
  if (id == null || id < 0 || id >= format.count) {
    return (code: null, problem: 'This marker has a number from 0 to ${format.count - 1}.');
  }
  return _made(codes.encodeAruco(id: id, format: format), kind, (c) => (c.toSvg(), c.toImage));
}

_Made _compact(PlainKind kind, String text) =>
    switch (kind == PlainKind.rmqr ? encodeRmqr(text: text) : encodeMicroQr(text: text)) {
      QrSuccess(:final value) => (
        code: PlainCode._(
          kind,
          svg: value.toSvg(),
          imageOf: (scale) => value.toImage(scale: scale),
        ),
        problem: null,
      ),
      QrFailure(:final message) => _failed(kind, message),
    };

_Made _made<T>(
  codes.CodeResult<T> result,
  PlainKind kind,
  (String, codes.CodeImage Function({int scale})) Function(T code) draw,
) {
  switch (result) {
    case codes.CodeFailure(:final message):
      return _failed(kind, message);
    case codes.CodeSuccess(:final value):
      final (svg, imageOf) = draw(value);
      return (
        code: PlainCode._(
          kind,
          svg: svg,
          imageOf: (scale) => _qrImage(imageOf(scale: scale)),
        ),
        problem: null,
      );
  }
}

_Made _failed(PlainKind kind, String message) => (
  code: null,
  problem: 'A ${kind.label} cannot hold this${message.isEmpty ? '' : ': $message'}. It needs: ${kind.hint}.',
);

/// Returns the pixels of [image], which pure_codes gives in grayscale, for the PNG file.
QrImage _qrImage(codes.CodeImage image) =>
    QrImage(width: image.width, height: image.height, data: image.data, format: ImageFormat.grayscale);

codes.CodeImage _codeImage(QrImage image) =>
    codes.CodeImage(width: image.width, height: image.height, data: image.data, format: codes.ImageFormat.grayscale);
