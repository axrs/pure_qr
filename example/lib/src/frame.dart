import 'dart:typed_data';

import 'package:camera/camera.dart' show CameraImage;
import 'package:pure_qr/pure_qr.dart';

/// The brightness plane of one camera frame.
typedef LumaFrame = ({int width, int height, Uint8List bytes, int bytesPerRow});

/// Returns the brightness plane of [image]. In the YUV formats of Android, the first plane is the brightness.
LumaFrame lumaFrameOf(CameraImage image) {
  final plane = image.planes.first;
  return (width: image.width, height: image.height, bytes: plane.bytes, bytesPerRow: plane.bytesPerRow);
}

/// Returns a grayscale [QrImage] of [frame], with no conversion of the pixels.
///
/// If [copy] is `true`, the image has a copy of the bytes. The camera uses the buffer again after the callback, so
/// copy the bytes before the decode continues in another isolate.
QrImage lumaImageOf(LumaFrame frame, {bool copy = false}) => QrImage(
  width: frame.width,
  height: frame.height,
  data: copy ? Uint8List.fromList(frame.bytes) : frame.bytes,
  format: ImageFormat.grayscale,
  bytesPerRow: frame.bytesPerRow,
);
