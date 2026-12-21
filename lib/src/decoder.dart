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
import 'package:pure_qr/src/measured_image.dart';
import 'package:pure_qr/src/result.dart';

/// Decodes QR codes from the pixels of an image.
class QrDecoder {
  /// Decodes the QR codes in [image].
  ///
  /// The result is a [QrSuccess] with a list of the codes. The list is empty if the image has no code that the decoder
  /// can read. The decoder skips a code that it cannot read.
  ///
  /// The [options] can stop at the first code, which is much faster for one code. They can also return each text only
  /// one time, which is the default, and ask for an image of each code. Use one [state] for many images to use its
  /// buffers again.
  ///
  /// The result is a [QrFailure] if the options are not valid, if the data of the image is too short, or if the image is
  /// too small.
  static QrResult<List<QrDecodeResult>> decode(
    QrImage image, {
    QrDecoderState? state,
    QrDecodeOptions options = const QrDecodeOptions(),
  }) {
    if (_failureOf(image, options) case final failure?) return failure;
    qrLog(() => 'QrDecoder.decode(size: ${image.width}x${image.height})');
    if (options.stopAtFirst) {
      if (_decodeProminent(image, state: state, options: options) case final result?) return QrSuccess([result]);
    }
    final results = FrameScanner(image, options: options, state: state ?? QrDecoderState()).scan();
    final selected = options.uniqueOnly ? _withoutDuplicates(results) : results;
    return QrSuccess([...options.stopAtFirst ? selected.take(1) : selected]);
  }

  /// Returns the cause if the decoder cannot use [image] or [options], or `null` if it can.
  static QrFailure<List<QrDecodeResult>>? _failureOf(QrImage image, QrDecodeOptions options) {
    if (options.resultImage.problem case final problem?) return QrFailure(.invalidOptions, problem);
    final QrImage(:width, :height, :data) = image;
    if (width < 1 || height < 1 || data.length < (height - 1) * image.bytesPerRow + width * image.pixelStride) {
      return QrFailure(.invalidImage, 'the image of ${width}x$height has only ${data.length} bytes of data');
    }
    if (width < kMinImageSide || height < kMinImageSide) {
      return QrFailure(.imageTooSmall, 'the image of ${width}x$height is smaller than ${kMinImageSide}x$kMinImageSide');
    }
    return null;
  }

  /// Returns the most prominent code of [image], or `null` if the fast search does not read one.
  ///
  /// This search binarizes the image one time, so it is fast. The strict check of the finder patterns can reject a
  /// code with much distortion. Then the function tries again with less strict checks.
  static QrDecodeResult? _decodeProminent(
    QrImage image, {
    required QrDecoderState? state,
    required QrDecodeOptions options,
  }) {
    final bitmap = Binarizer.toBitmap(image, state: state);
    for (final strict in const [true, false]) {
      final code = Detector.detect(bitmap, strict: strict, state: state);
      if (code == null) continue;
      if (readCode(image, options, code) case final result?) return result;
    }
    return null;
  }

  static Iterable<QrDecodeResult> _withoutDuplicates(Iterable<QrDecodeResult> results) {
    final texts = <String>{};
    return results.where((result) => texts.add(result.text));
  }

  /// Decodes the modules of one code, and returns its text and its parameters.
  ///
  /// The bitmap [modules] has one pixel for each module, and no border. The result is a [QrFailure] with
  /// [QrFailureReason.invalidBitmap] if the size is not the size of a version, and with
  /// [QrFailureReason.unreadableCode] if the code has too many errors.
  static QrResult<QrCodeContent> decodeBitmap(Bitmap modules) {
    if (!hasCodeSize(modules)) {
      return QrFailure(
        .invalidBitmap,
        'a code has 21 to 177 modules on a side, not ${modules.width}x${modules.height}',
      );
    }
    final content = readModules(modules);
    return content == null ? const QrFailure(.unreadableCode) : QrSuccess(content);
  }
}
