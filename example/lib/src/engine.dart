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
  final results = worker == null ? _decodeHere(image, settings) : await _decodeOn(worker, image, settings);
  watch.stop();
  return (results: results, copy: copy, decode: watch.elapsed - copy);
}

List<QrDecodeResult> _decodeHere(QrImage image, ScanSettings settings) {
  if (settings.multi) return QrDecoder.decodeMulti(image, options: settings.options);
  try {
    return [QrDecoder.decode(image, options: settings.options)];
  } on Exception {
    // The frame has no code that the decoder can read.
    return const [];
  }
}

Future<List<QrDecodeResult>> _decodeOn(QrWorker worker, QrImage image, ScanSettings settings) async {
  try {
    if (settings.multi) return await worker.decodeMulti(image, options: settings.options);
    return [await worker.decode(image, options: settings.options)];
  } on Exception {
    // The frame has no code, or the worker stopped.
    return const [];
  }
}
