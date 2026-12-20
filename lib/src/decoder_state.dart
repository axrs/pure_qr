import 'dart:typed_data';

import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/pattern.dart';

/// Buffers that the decoder can use again for the next image.
///
/// This gives the garbage collector less work. Do not use one state in two isolates, and do not use it for two images
/// at the same time.
class QrDecoderState {
  /// Creates a state with empty buffers.
  QrDecoderState();

  final DecoderBuffers _buffers = DecoderBuffers();

  /// The brightness buffer. Only the tests of this package use it.
  Uint8List get instanceBrightness => _buffers._brightness;
}

/// Returns the buffers of [state], or new buffers if there is no state.
DecoderBuffers buffersOf(QrDecoderState? state) => state?._buffers ?? .new();

/// The large objects that the steps of a decode write to.
final class DecoderBuffers {
  Uint8List _brightness = Uint8List(0);
  Uint32List _blocks = Uint32List(0);

  /// The image in black and white.
  final Bitmap binarized = Bitmap(width: 1, height: 1);

  /// The image without isolated pixels.
  final Bitmap despeckled = Bitmap(width: 1, height: 1);

  /// The modules of one code.
  final Bitmap sampled = Bitmap(width: 1, height: 1);

  /// The positions that can be finder patterns.
  final List<Pattern> candidates = [];

  /// Returns a buffer for the brightness of [length] pixels or more. It can contain old values.
  Uint8List brightness(int length) => _brightness.length >= length ? _brightness : _brightness = Uint8List(length);

  /// Returns a buffer for [length] blocks or more. It can contain old values.
  Uint32List blocks(int length) => _blocks.length >= length ? _blocks : _blocks = Uint32List(length);
}
