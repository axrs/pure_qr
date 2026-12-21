import 'dart:isolate';
import 'dart:typed_data';

import 'package:pure_qr/src/bounds.dart';
import 'package:pure_qr/src/decode_options.dart';
import 'package:pure_qr/src/decode_result.dart';
import 'package:pure_qr/src/image.dart';
import 'package:pure_qr/src/info.dart';
import 'package:pure_qr/src/pattern.dart';
import 'package:pure_qr/src/result.dart';
import 'package:pure_qr/src/result_image.dart';

// The messages between the isolates of a `QrWorker` are maps. For each type, one function writes the map and the next
// function reads it. When you add a field to a type, add it to the two functions.

/// A message between isolates.
typedef Message = Map<String, Object?>;

/// Returns [image] as a message. The isolates do not share the pixels, but the receiver does not copy them.
Message writeImage(QrImage image) => {
  'width': image.width,
  'height': image.height,
  'data': TransferableTypedData.fromList([image.data]),
  'format': image.format.name,
  'bytesPerRow': image.bytesPerRow,
  'pixelStride': image.pixelStride,
};

/// Returns the image of a message of [writeImage]. A message has its pixels only one time.
QrImage readImage(Message message) => .new(
  width: message['width']! as int,
  height: message['height']! as int,
  data: _readBytes(message),
  format: ImageFormat.values.byName(message['format']! as String),
  bytesPerRow: message['bytesPerRow']! as int,
  pixelStride: message['pixelStride']! as int,
);

/// Returns [options] as a message.
Message writeOptions(QrDecodeOptions options) => {
  'mode': options.resultImage.mode.name,
  'format': options.resultImage.format.name,
  'padding': options.resultImage.padding,
  'maxDimension': options.resultImage.maxDimension,
  'stopAtFirst': options.stopAtFirst,
  'uniqueOnly': options.uniqueOnly,
};

/// Returns the options of a message of [writeOptions].
QrDecodeOptions readOptions(Message message) => .new(
  resultImage: QrResultImageOptions(
    mode: QrResultImageMode.values.byName(message['mode']! as String),
    format: QrResultImageFormat.values.byName(message['format']! as String),
    padding: message['padding']! as int,
    maxDimension: message['maxDimension'] as int?,
  ),
  stopAtFirst: message['stopAtFirst']! as bool,
  uniqueOnly: message['uniqueOnly']! as bool,
);

/// Returns the result of a decode as a message: the codes of a success, or the cause of a failure.
Message writeResponse(QrResult<List<QrDecodeResult>> response) => switch (response) {
  QrSuccess(:final value) => {
    'results': [for (final result in value) writeResult(result)],
  },
  QrFailure(:final reason, :final message) => {'reason': reason.name, 'message': message},
};

/// Returns the result of a decode in a message of [writeResponse].
QrResult<List<QrDecodeResult>> readResponse(Message message) => switch (message['results']) {
  final List<Object?> results => QrSuccess([for (final result in results) readResult(result! as Message)]),
  _ => QrFailure(QrFailureReason.values.byName(message['reason']! as String), message['message']! as String),
};

/// Returns [result] as a message.
Message writeResult(QrDecodeResult result) {
  final resultImage = result.resultImage;
  return {
    'text': result.text,
    'bounds': _writeBounds(result.bounds),
    'points': [for (final point in result.points) _writePattern(point)],
    'version': result.version,
    'size': result.size,
    'ecc': result.ecc.name,
    'mask': result.mask,
    'moduleSize': result.moduleSize,
    'resultImage': resultImage == null ? null : _writeResultImage(resultImage),
  };
}

/// Returns the result of a message of [writeResult].
QrDecodeResult readResult(Message message) {
  final resultImage = message['resultImage'] as Message?;
  return .new(
    text: message['text']! as String,
    bounds: _readBounds(message['bounds']! as Message),
    points: [for (final point in message['points']! as List<Object?>) _readPattern(point! as Message)],
    version: message['version']! as int,
    size: message['size']! as int,
    ecc: ErrorCorrection.values.byName(message['ecc']! as String),
    mask: message['mask']! as int,
    moduleSize: message['moduleSize']! as double,
    resultImage: resultImage == null ? null : _readResultImage(resultImage),
  );
}

Message _writeBounds(QrBounds bounds) => {
  'minX': bounds.minX,
  'minY': bounds.minY,
  'maxX': bounds.maxX,
  'maxY': bounds.maxY,
};

QrBounds _readBounds(Message message) => .new(
  minX: message['minX']! as double,
  minY: message['minY']! as double,
  maxX: message['maxX']! as double,
  maxY: message['maxY']! as double,
);

Message _writePattern(Pattern pattern) => {
  'x': pattern.x,
  'y': pattern.y,
  'moduleSize': pattern.moduleSize,
  'count': pattern.count,
};

Pattern _readPattern(Message message) => .new(
  x: message['x']! as double,
  y: message['y']! as double,
  moduleSize: message['moduleSize']! as double,
  count: message['count']! as int,
);

Message _writeResultImage(QrResultImage image) => {
  'width': image.width,
  'height': image.height,
  'data': TransferableTypedData.fromList([image.data]),
  'format': image.format.name,
  'mode': image.mode.name,
  'sourceRect': _writeRect(image.sourceRect),
  'bytesPerRow': image.bytesPerRow,
  'pixelStride': image.pixelStride,
};

QrResultImage _readResultImage(Message message) => .new(
  width: message['width']! as int,
  height: message['height']! as int,
  data: _readBytes(message),
  format: QrResultImageFormat.values.byName(message['format']! as String),
  mode: QrResultImageMode.values.byName(message['mode']! as String),
  sourceRect: _readRect(message['sourceRect']! as Message),
  bytesPerRow: message['bytesPerRow']! as int,
  pixelStride: message['pixelStride']! as int,
);

Message _writeRect(QrRect rect) => {'left': rect.left, 'top': rect.top, 'width': rect.width, 'height': rect.height};

QrRect _readRect(Message message) => .new(
  left: message['left']! as int,
  top: message['top']! as int,
  width: message['width']! as int,
  height: message['height']! as int,
);

Uint8List _readBytes(Message message) => (message['data']! as TransferableTypedData).materialize().asUint8List();
