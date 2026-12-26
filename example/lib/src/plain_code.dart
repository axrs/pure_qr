import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_codes/pure_codes.dart' as codes;
import 'package:pure_qr/pure_qr.dart';

import 'code_type.dart';
import 'frame.dart';

/// The approximate width of the pixels of a code, for a sharp preview.
const _targetWidth = 900;

/// The height of the bars of a barcode, in modules.
const _barHeight = 50;

/// A code with no style: its pixels and its SVG text, or the [error] if the text does not agree with the kind.
typedef PlainCode = ({LumaFrame? image, String? svg, String? error});

/// Returns the code of the kind [type] with [text].
///
/// If [showText] is `true`, a barcode has its text below the bars.
PlainCode encodePlain(CodeType type, String text, {bool showText = false}) => switch (type) {
  CodeType.qr => _ofQr(
    encodeQR(text: text),
    (code) => (pixelsOf: (scale) => _luma(code.toBitmap(border: 4, scale: scale)), svg: _svgOf(code)),
  ),
  CodeType.microQr => _ofQr(encodeMicroQr(text: text), _compact),
  CodeType.rmqr => _ofQr(encodeRmqr(text: text), _compact),
  CodeType.aztec => _of(
    codes.encodeAztec(text: text),
    (code) => (pixelsOf: (scale) => _frame(code.toImage(scale: scale)), svg: code.toSvg()),
  ),
  CodeType.dataMatrix => _of(
    codes.encodeDataMatrix(text: text),
    (code) => (pixelsOf: (scale) => _frame(code.toImage(scale: scale)), svg: code.toSvg()),
  ),
  CodeType.pdf417 => _of(
    codes.encodePdf417(text: text),
    (code) => (pixelsOf: (scale) => _frame(code.toImage(scale: scale)), svg: code.toSvg()),
  ),
  CodeType.maxiCode => _of(
    codes.encodeMaxiCode(text: text),
    (code) => (pixelsOf: (scale) => _frame(code.toImage(scale: scale)), svg: code.toSvg()),
  ),
  CodeType.ring => _of(
    codes.encodeRing(text: text),
    (code) => (pixelsOf: (scale) => _frame(code.toImage(scale: scale)), svg: code.toSvg()),
  ),
  _ => switch (type.format) {
    final codes.BarcodeFormat format => _barcode(text, format, showText: showText),
    final codes.ArucoFormat format => _marker(text, format),
    _ => _failed('The app cannot create this kind'),
  },
};

/// Returns the SVG text of a QR code with no style. The values of the style are correct, so it cannot fail.
String _svgOf(QrSymbol code) => QrSvg.render(code).valueOrNull ?? '';

/// A drawing of a code: a function that gives the pixels with a width of a module, and the SVG text.
typedef _Drawing = ({LumaFrame Function(int scale) pixelsOf, String svg});

_Drawing _compact(CompactQrSymbol code) => (pixelsOf: (scale) => _luma(code.toBitmap(scale: scale)), svg: code.toSvg());

PlainCode _barcode(String text, codes.BarcodeFormat format, {required bool showText}) {
  // The rows of a stacked code share the height, so a code with more rows needs more.
  final height = format == codes.BarcodeFormat.dataBarExpandedStacked ? 2 * _barHeight : _barHeight;
  return _of(
    codes.encodeBarcode(text: text, format: format),
    (code) => (
      pixelsOf: (scale) => _frame(code.toImage(height: height, scale: scale, showText: showText)),
      svg: code.toSvg(height: height, showText: showText),
    ),
  );
}

PlainCode _marker(String text, codes.ArucoFormat format) {
  final id = int.tryParse(text);
  if (id == null) return _failed('A marker has only a number, from 0 to ${format.count - 1}');
  return _of(
    codes.encodeAruco(id: id, format: format),
    (code) => (pixelsOf: (scale) => _frame(code.toImage(scale: scale)), svg: code.toSvg()),
  );
}

PlainCode _of<T>(codes.CodeResult<T> result, _Drawing Function(T code) draw) => switch (result) {
  codes.CodeSuccess(:final value) => _drawn(draw(value)),
  codes.CodeFailure(:final message) => _failed(message),
};

PlainCode _ofQr<T>(QrResult<T> result, _Drawing Function(T code) draw) => switch (result) {
  QrSuccess(:final value) => _drawn(draw(value)),
  QrFailure(:final message) => _failed(message),
};

PlainCode _failed(String message) =>
    (image: null, svg: null, error: message.isEmpty ? 'This kind cannot hold the text' : message);

PlainCode _drawn(_Drawing drawing) {
  final small = drawing.pixelsOf(1);
  final scale = math.max(1, _targetWidth ~/ small.width);
  return (image: scale == 1 ? small : drawing.pixelsOf(scale), svg: drawing.svg, error: null);
}

LumaFrame _luma(Bitmap bitmap) {
  final Bitmap(:width, :height) = bitmap;
  final bytes = Uint8List(width * height);
  for (var i = 0; i < bytes.length; i++) {
    bytes[i] = bitmap.get(x: i % width, y: i ~/ width) ? 0 : 255;
  }
  return (width: width, height: height, bytes: bytes, bytesPerRow: width);
}

/// Returns the pixels of [image], which pure_codes gives in grayscale.
LumaFrame _frame(codes.CodeImage image) =>
    (width: image.width, height: image.height, bytes: image.data, bytesPerRow: image.bytesPerRow);
