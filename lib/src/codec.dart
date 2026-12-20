import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/decode_options.dart';
import 'package:pure_qr/src/decode_result.dart';
import 'package:pure_qr/src/decoder.dart';
import 'package:pure_qr/src/decoder_state.dart';
import 'package:pure_qr/src/encode_qr.dart' as functions;
import 'package:pure_qr/src/image.dart';
import 'package:pure_qr/src/opts.dart';

/// Generates and reads QR codes with methods that a test can replace.
///
/// Give an app a [QrCodec] instead of a call to `encodeQR` or `QrDecoder`. A test then gives the app its own class that
/// implements [QrCodec].
interface class QrCodec {
  /// Creates a codec. It has no state, so one codec is sufficient for an app.
  const QrCodec();

  /// Does the same as the function `encodeQR`.
  Bitmap encodeQR({required String text, QrOpts? opts}) => functions.encodeQR(text: text, opts: opts);

  /// Does the same as [QrDecoder.decode].
  QrDecodeResult decodeQR(
    QrImage image, {
    QrDecoderState? state,
    QrDecodeOptions options = const QrDecodeOptions(),
  }) => QrDecoder.decode(image, state: state, options: options);

  /// Does the same as [QrDecoder.decodeMulti].
  List<QrDecodeResult> decodeMultiQR(
    QrImage image, {
    QrDecoderState? state,
    QrDecodeOptions options = const QrDecodeOptions(),
  }) => QrDecoder.decodeMulti(image, state: state, options: options);
}
