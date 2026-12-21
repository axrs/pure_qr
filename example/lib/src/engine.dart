import 'package:pure_qr/pure_qr.dart';

import 'frame.dart';
import 'settings.dart';

/// The codes in one frame, and the time of each step.
typedef FrameResult = ({List<QrDecodeResult> results, Duration copy, Duration decode});

/// Decodes [frame] with [settings]. If [worker] is not `null`, the worker decodes it.
///
/// The function reads the bytes of [frame] before its first `await`. Thus the caller can give the buffer of the camera.
Future<FrameResult> decodeFrame(LumaFrame frame, ScanSettings settings, {QrWorker? worker}) async {
  final watch = Stopwatch()..start();
  final image = lumaImageOf(frame, copy: worker != null);
  final copy = watch.elapsed;
  final result = worker == null
      ? QrDecoder.decode(image, options: settings.options)
      : await worker.decode(image, options: settings.options);
  watch.stop();
  return (results: _codesOf(result), copy: copy, decode: watch.elapsed - copy);
}

List<QrDecodeResult> _codesOf(QrResult<List<QrDecodeResult>> result) => switch (result) {
  QrSuccess(:final value) => value,
  // The frame is too small, a newer frame replaced it, or the worker stopped. The frame then has no code to show.
  QrFailure() => const [],
};
