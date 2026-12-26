import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/debug.dart';
import 'package:pure_qr/src/decoder_state.dart';
import 'package:pure_qr/src/image.dart';
import 'package:pure_qr/src/measured_image.dart';

/// The measurements of an image, and the image in black and white. They use the buffers of a state.
typedef BinarizedImage = ({MeasuredImage measured, Bitmap bitmap});

/// Converts an image to black and white.
class Binarizer {
  /// Converts [image] to a [Bitmap] in which `true` is a dark pixel.
  ///
  /// The threshold is different for each block of pixels, because the light on a photo is not the same everywhere.
  ///
  /// Throws an [Exception] if the data of the image is too short, or if the image is too small.
  static Bitmap toBitmap(QrImage image, {QrDecoderState? state}) => measure(image, state: state).bitmap;

  /// Does the same as [toBitmap], and also returns the measurements. They can give more bitmaps of the same image.
  static BinarizedImage measure(QrImage image, {QrDecoderState? state}) {
    qrLog(() => 'Binarizer.toBitmap(size: ${image.width}x${image.height})');
    final buffers = buffersOf(state);
    final measured = MeasuredImage.of(image, buffers: buffers);
    return (measured: measured, bitmap: measured.toBitmap(out: buffers.binarized));
  }
}
