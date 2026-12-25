import 'package:pure_qr/src/image.dart';
import 'package:pure_qr/src/measured_image.dart';
import 'package:pure_qr/src/result.dart';

/// Returns the cause if a decoder cannot use [image], or `null` if it can.
QrFailure<T>? failureOfImage<T>(QrImage image) {
  final QrImage(:width, :height, :data) = image;
  if (width < 1 || height < 1 || data.length < (height - 1) * image.bytesPerRow + width * image.pixelStride) {
    return QrFailure(.invalidImage, 'the image of ${width}x$height has only ${data.length} bytes of data');
  }
  if (width < kMinImageSide || height < kMinImageSide) {
    return QrFailure(.imageTooSmall, 'the image of ${width}x$height is smaller than ${kMinImageSide}x$kMinImageSide');
  }
  return null;
}
