import 'package:pure_codes/src/core/image.dart';
import 'package:pure_codes/src/core/measured_image.dart';
import 'package:pure_codes/src/core/result.dart';

/// Returns the cause if a decoder cannot use [image], or `null` if it can.
CodeFailure<T>? failureOfImage<T>(CodeImage image) {
  final CodeImage(:width, :height, :data) = image;
  if (width < 1 || height < 1 || data.length < (height - 1) * image.bytesPerRow + width * image.pixelStride) {
    return CodeFailure(.invalidImage, 'the image of ${width}x$height has only ${data.length} bytes of data');
  }
  if (width < kMinImageSide || height < kMinImageSide) {
    return CodeFailure(.imageTooSmall, 'the image of ${width}x$height is smaller than ${kMinImageSide}x$kMinImageSide');
  }
  return null;
}
