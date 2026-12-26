import 'dart:js_interop';

/// A frame that the page sends to the worker.
extension type FrameMessage._(JSObject _) implements JSObject {
  /// Creates a message. The `groups` are the names of the kinds to look for, with a comma between them.
  external factory FrameMessage({int width, int height, JSArrayBuffer pixels, String groups});

  /// The width of the frame, in pixels.
  external int get width;

  /// The height of the frame, in pixels.
  external int get height;

  /// The pixels, with 4 bytes for each.
  external JSArrayBuffer get pixels;

  /// The names of the kinds to look for.
  external String get groups;
}
