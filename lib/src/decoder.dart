import 'package:pure_qr/src/binarizer.dart';
import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/code_frame.dart';
import 'package:pure_qr/src/code_words.dart';
import 'package:pure_qr/src/debug.dart';
import 'package:pure_qr/src/decode_options.dart';
import 'package:pure_qr/src/decode_result.dart';
import 'package:pure_qr/src/decoder_state.dart';
import 'package:pure_qr/src/despeckle.dart';
import 'package:pure_qr/src/detector.dart';
import 'package:pure_qr/src/finder.dart';
import 'package:pure_qr/src/format_info.dart';
import 'package:pure_qr/src/image.dart';
import 'package:pure_qr/src/info.dart';
import 'package:pure_qr/src/pattern.dart';
import 'package:pure_qr/src/payload.dart';
import 'package:pure_qr/src/result_image_extractor.dart';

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
    try {
      return _toResult(image, options, Detector.detect(bitmap, state: state));
    } on Exception catch (_) {
      // The strict check of the finder patterns can reject a code with much distortion.
      return _toResult(image, options, Detector.detect(bitmap, strict: false, state: state));
    }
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
    final bitmap = Binarizer.toBitmap(image, state: state);
    // The decoder looks for the next code only when the list needs it.
    final results = _readAll(image, options, bitmap, buffers: buffersOf(state));
    final selected = options.uniqueOnly ? _withoutDuplicates(results) : results;
    return [...options.stopAtFirst ? selected.take(1) : selected];
  }

  static Iterable<QrDecodeResult> _readAll(
    QrImage image,
    QrDecodeOptions options,
    Bitmap bitmap, {
    required DecoderBuffers buffers,
  }) sync* {
    var isFound = false;
    for (final variant in _variantsOf(bitmap, buffers)) {
      for (final result in readEachTrio(
        variant,
        read: (trio) => _tryDecode(image, options, (variant, trio), buffers: buffers),
      )) {
        isFound = true;
        yield result;
      }
      if (isFound) return;
    }
  }

  /// Returns the bitmap, then its negative for a light code on a dark background, then the same two without noise.
  static Iterable<Bitmap> _variantsOf(Bitmap bitmap, DecoderBuffers buffers) sync* {
    yield bitmap;
    yield bitmap.negated();
    final smooth = despeckle(bitmap, out: buffers.despeckled);
    yield smooth;
    yield smooth.negated();
  }

  static QrDecodeResult? _tryDecode(
    QrImage image,
    QrDecodeOptions options,
    (Bitmap, FinderPoints) source, {
    required DecoderBuffers buffers,
  }) {
    final (bitmap, trio) = source;
    try {
      return _toResult(image, options, Detector.detectTrio(bm: bitmap, trio: trio, buffers: buffers));
    } on Exception catch (error) {
      // The three patterns are not one code, or the code has too many errors.
      qrLog(() => 'QrDecoder.decodeMulti: skipping undecodable trio ($error)');
      return null;
    }
  }

  static Iterable<QrDecodeResult> _withoutDuplicates(Iterable<QrDecodeResult> results) {
    final texts = <String>{};
    return results.where((result) => texts.add(result.text));
  }

  static QrDecodeResult _toResult(QrImage image, QrDecodeOptions options, DetectedCode code) {
    final (:text, :version, :ecc, :mask) = decodeBitmapDetailed(code.bits);
    final frame = CodeFrame.of(code);
    return QrDecodeResult(
      text: text,
      bounds: frame.bounds,
      points: code.points,
      version: version,
      size: frame.size,
      ecc: ecc,
      mask: mask,
      moduleSize: frame.moduleSize,
      resultImage: extractResultImage(image, options.resultImage, bits: code.bits, frame: frame),
    );
  }

  /// Decodes the modules of one code and returns its text. See [decodeBitmapDetailed].
  static String decodeBitmap(Bitmap bm) => decodeBitmapDetailed(bm).text;

  /// Decodes the modules of one code and returns its text and its parameters.
  ///
  /// The bitmap [bm] has one pixel for each module, and no border.
  ///
  /// Throws an [Exception] if the size is not possible or if there are too many errors.
  static ({String text, int version, ErrorCorrection ecc, int mask}) decodeBitmapDetailed(Bitmap bm) {
    qrLog(() => 'QrDecoder.decodeBitmap(size: ${bm.width}x${bm.height})');
    final size = bm.height;
    if (size < 21 || size % 4 != 1 || size != bm.width) throw Exception('decode: invalid size=$size');

    final info = readCodeInfo(bm);
    final data = readData(bm, info);
    final text = decodePayload(data, version: info.version);
    return (text: text, version: info.version, ecc: info.ecc, mask: info.mask);
  }
}
