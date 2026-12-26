import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/code_reader.dart';
import 'package:pure_qr/src/debug.dart';
import 'package:pure_qr/src/decode_options.dart';
import 'package:pure_qr/src/decode_result.dart';
import 'package:pure_qr/src/decoder_state.dart';
import 'package:pure_qr/src/image.dart';
import 'package:pure_qr/src/image_decoder.dart';
import 'package:pure_qr/src/result.dart';

/// Decodes QR codes from the pixels of an image.
class QrDecoder {
  /// Decodes the QR codes in [image].
  ///
  /// The result is a [QrSuccess] with a list of the codes. The list is empty if the image has no code that the decoder
  /// can read. The decoder skips a code that it cannot read.
  ///
  /// The [options] can stop at the first code, which is much faster for one code. They can also return each text only
  /// one time, which is the default, and ask for an image of each code. A [stopAtFirst] of `true` is a short form of the
  /// option with the same name. Use one [state] for many images to use its buffers again.
  ///
  /// The result is a [QrFailure] if the options are not valid, if the data of the image is too short, or if the image is
  /// too small.
  static QrResult<List<QrDecodeResult>> decode(
    QrImage image, {
    QrDecoderState? state,
    QrDecodeOptions options = const QrDecodeOptions(),
    bool stopAtFirst = false,
  }) {
    qrLog(() => 'QrDecoder.decode(size: ${image.width}x${image.height})');
    return decodeImage(
      image,
      state: state ?? QrDecoderState(),
      options: stopAtFirst && !options.stopAtFirst ? options.withStopAtFirst() : options,
    );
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
