import 'package:pure_qr/src/binarizer.dart';
import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/code_reader.dart';
import 'package:pure_qr/src/decode_options.dart';
import 'package:pure_qr/src/decode_result.dart';
import 'package:pure_qr/src/decoder_state.dart';
import 'package:pure_qr/src/detector.dart';
import 'package:pure_qr/src/frame_scanner.dart';
import 'package:pure_qr/src/image.dart';
import 'package:pure_qr/src/image_check.dart';
import 'package:pure_qr/src/result.dart';

/// Decodes the codes of [image]. This is the work of `QrDecoder.decode` and of `QrVideoDecoder.decode`.
///
/// The [turn] is for a frame of a video, which has a limit of time.
QrResult<List<QrDecodeResult>> decodeImage(
  QrImage image, {
  required QrDecoderState state,
  required QrDecodeOptions options,
  VideoTurn? turn,
}) {
  if (_failureOf(image, options) case final failure?) return failure;
  final binarized = Binarizer.measure(image, state: state);
  if (options.stopAtFirst) {
    final result = _decodeProminent(image, binarized.bitmap, state: state, options: options);
    if (result != null) return QrSuccess([result]);
  }
  final results = FrameScanner(image, binarized, options: options, state: state, turn: turn).scan();
  final selected = options.uniqueOnly ? _withoutDuplicates(results) : results;
  return QrSuccess([...options.stopAtFirst ? selected.take(1) : selected]);
}

/// Returns the cause if the decoder cannot use [image] or [options], or `null` if it can.
QrFailure<List<QrDecodeResult>>? _failureOf(QrImage image, QrDecodeOptions options) {
  if (options.resultImage.problem case final problem?) return QrFailure(.invalidOptions, problem);
  return failureOfImage(image);
}

/// Returns the most prominent code of [image], or `null` if the fast search does not read one.
///
/// This search uses only one [bitmap] of the image, so it is fast. The strict check of the finder patterns can reject a
/// code with much distortion. Then the function tries again with less strict checks.
QrDecodeResult? _decodeProminent(
  QrImage image,
  Bitmap bitmap, {
  required QrDecoderState state,
  required QrDecodeOptions options,
}) {
  for (final strict in const [true, false]) {
    final code = Detector.detect(bitmap, strict: strict, state: state);
    if (code == null) continue;
    if (readCode(image, options, code) case final result?) return result;
  }
  return null;
}

Iterable<QrDecodeResult> _withoutDuplicates(Iterable<QrDecodeResult> results) {
  final texts = <String>{};
  return results.where((result) => texts.add(result.text));
}
