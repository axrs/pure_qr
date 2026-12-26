import 'package:pure_qr/src/decode_options.dart';
import 'package:pure_qr/src/decode_result.dart';
import 'package:pure_qr/src/decoder_state.dart';
import 'package:pure_qr/src/image.dart';
import 'package:pure_qr/src/image_decoder.dart';
import 'package:pure_qr/src/result.dart';

/// Decodes the QR codes in the frames of a video, for example from a camera.
///
/// `QrDecoder.decode` does all its searches on each image, and some of them are slow. This class does the fast searches
/// on each frame. It divides the slow searches, which are for very small, pale and dark codes, between the frames. Thus
/// each frame needs much less time, and such a code is in the result of only some frames.
///
/// Use one decoder for one video, and give it the frames in their order. Do not use one decoder in two isolates.
final class QrVideoDecoder {
  /// Creates a decoder for one video.
  ///
  /// The [frameBudget] is the time for one frame. When it is over, the decoder does not start more searches, so a frame
  /// can need a few milliseconds more. The default is for 60 frames in one second. A longer time reads more codes with a
  /// covered corner in each frame.
  QrVideoDecoder({this.frameBudget = const Duration(milliseconds: 16)});

  /// The time for one frame.
  final Duration frameBudget;

  final QrDecoderState _state = QrDecoderState();

  /// The numbers of the frames.
  final Iterator<int> _numbers = _count().iterator;

  /// Decodes the QR codes in the next [frame].
  ///
  /// The result and the [options] are the same as those of `QrDecoder.decode`.
  QrResult<List<QrDecodeResult>> decode(QrImage frame, {QrDecodeOptions options = const QrDecodeOptions()}) {
    _numbers.moveNext();
    final watch = Stopwatch()..start();
    return decodeImage(
      frame,
      state: _state,
      options: options,
      turn: (
        index: _numbers.current,
        // The addition of 1 prevents a division by zero.
        elapsedShare: () => watch.elapsedMicroseconds / (frameBudget.inMicroseconds + 1),
      ),
    );
  }
}

Iterable<int> _count() sync* {
  for (var number = 0; ; number++) {
    yield number;
  }
}
