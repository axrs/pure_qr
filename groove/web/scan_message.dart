import 'dart:js_interop';
import 'dart:typed_data';

import 'package:groove/groove.dart';

/// A picture for the worker.
extension type PictureMessage._(JSObject _) implements JSObject {
  /// Creates the message. The [pixels] are red, green, blue and alpha.
  external factory PictureMessage({JSArrayBuffer pixels, int width, int height});

  /// The pixels.
  external JSArrayBuffer get pixels;

  /// The number of columns.
  external int get width;

  /// The number of rows.
  external int get height;
}

/// The answer of the worker.
extension type ReadingMessage._(JSObject _) implements JSObject {
  /// Creates the message.
  external factory ReadingMessage({String state, int type, JSUint8Array? content, String size, double value});

  /// Puts a [reading] in a message.
  factory ReadingMessage.of(GrooveReading reading) => switch (reading) {
    GrooveRead(:final message, :final size, :final error) => ReadingMessage(
      state: 'read',
      type: message.type,
      content: message.toBytes().toJS,
      size: size.name,
      value: error,
    ),
    GrooveUnclear(:final size, :final pixels) => ReadingMessage(
      state: 'unclear',
      size: size?.name ?? '',
      value: pixels,
    ),
    GrooveMissing() => ReadingMessage(state: 'missing', size: '', value: 0),
  };

  /// The kind of the reading.
  external String get state;

  /// The type of the message.
  external int get type;

  /// The bytes of the message.
  external JSUint8Array? get content;

  /// The name of the size, or an empty text.
  external String get size;

  /// The error, or the width of the disc in pixels.
  external double get value;

  /// Takes the reading out of the message.
  GrooveReading toReading() {
    final found = size.isEmpty ? null : GrooveSize.values.byName(size);
    final bytes = content?.toDart ?? Uint8List(0);
    final message = state == 'read' ? GrooveMessage.fromBytes(type, bytes) : null;
    if (message != null && found != null) return GrooveRead(message, found, value);
    return state == 'missing' ? const GrooveMissing() : GrooveUnclear(found, value);
  }
}
