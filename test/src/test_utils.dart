import 'dart:io';
import 'dart:typed_data';
import 'package:image/image.dart' as img;
import 'package:dart_pmqr/dart_pmqr.dart';

QrImage readJPEG(String path) {
  final bytes = File(path).readAsBytesSync();
  final image = img.decodeJpg(bytes);
  if (image == null) throw Exception('Failed to decode JPEG: $path');

  // Convert to RGBA bytes as expected by our decoder if we were following the JS version.
  // lib/src/decoder.dart seems to support multiple formats.
  
  final rgbaBytes = image.getBytes(order: img.ChannelOrder.rgba);
  
  return QrImage(
    width: image.width,
    height: image.height,
    data: Uint8List.fromList(rgbaBytes),
    format: ImageFormat.rgba,
  );
}
