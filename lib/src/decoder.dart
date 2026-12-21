import 'package:pure_qr/src/binarizer.dart';
import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/code_reader.dart';
import 'package:pure_qr/src/debug.dart';
import 'package:pure_qr/src/decode_options.dart';
import 'package:pure_qr/src/decode_result.dart';
import 'package:pure_qr/src/decoder_state.dart';
import 'package:pure_qr/src/detector.dart';
import 'package:pure_qr/src/frame_scanner.dart';
import 'package:pure_qr/src/image.dart';
import 'package:pure_qr/src/info.dart';

/// Decodes QR codes from the pixels of an image.
class QrDecoder {
  /// Decodes the most prominent QR code in [image].
  ///
  /// Use one [state] for many images to use its buffers again. The [options] can ask for an image of the code.
  ///
  /// Throws an [Exception] if there is no code or if it has too many errors, and an [ArgumentError] if the options are
  /// not valid. Use [decodeMulti] to find all the codes.
  static QrDecodeResult decode(
    QrImage image, {
    QrDecoderState? state,
    QrDecodeOptions options = const QrDecodeOptions(),
  }) {
    options.resultImage.validate();
    qrLog(() => 'QrDecoder.decode(size: ${image.width}x${image.height})');
    final bitmap = Binarizer.toBitmap(image, state: state);
    // The strict check of the finder patterns can reject a code with much distortion. Then try again with less strict
    // checks.
    final code = Detector.detect(bitmap, state: state);
    final result = code == null ? null : readCode(image, options, code);
    if (result != null) return result;
    final relaxed = Detector.detect(bitmap, strict: false, state: state);
    final relaxedResult = relaxed == null ? null : readCode(image, options, relaxed);
    if (relaxedResult == null) throw Exception('decode: the image has no code that the decoder can read');
    return relaxedResult;
  }

  /// Decodes all the QR codes in [image].
  ///
  /// Returns an empty list if there is no code. The function skips a code that it cannot decode. The [options] can stop
  /// at the first code, and can return each text only one time, which is the default. See [decode] for [state].
  ///
  /// Throws an [Exception] if the image is too small, and an [ArgumentError] if the options are not valid.
  static List<QrDecodeResult> decodeMulti(
    QrImage image, {
    QrDecoderState? state,
    QrDecodeOptions options = const QrDecodeOptions(),
  }) {
    options.resultImage.validate();
    qrLog(() => 'QrDecoder.decodeMulti(size: ${image.width}x${image.height})');
    final results = FrameScanner(image, options: options, state: state ?? QrDecoderState()).scan();
    final selected = options.uniqueOnly ? _withoutDuplicates(results) : results;
    return [...options.stopAtFirst ? selected.take(1) : selected];
  }

  static Iterable<QrDecodeResult> _withoutDuplicates(Iterable<QrDecodeResult> results) {
    final texts = <String>{};
    return results.where((result) => texts.add(result.text));
  }

  /// Decodes the modules of one code and returns its text. See [decodeBitmapDetailed].
  static String decodeBitmap(Bitmap bm) => decodeBitmapDetailed(bm).text;

  /// Decodes the modules of one code and returns its text and its parameters.
  ///
  /// The bitmap [bm] has one pixel for each module, and no border.
  ///
  /// Throws an [Exception] if the size is not possible or if there are too many errors.
  static ({String text, int version, ErrorCorrection ecc, int mask}) decodeBitmapDetailed(Bitmap bm) =>
      readModules(bm) ?? (throw Exception('decode: the modules are not a code'));
}
