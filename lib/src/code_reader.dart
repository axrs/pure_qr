import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/code_frame.dart';
import 'package:pure_qr/src/code_words.dart';
import 'package:pure_qr/src/debug.dart';
import 'package:pure_qr/src/decode_options.dart';
import 'package:pure_qr/src/decode_result.dart';
import 'package:pure_qr/src/detector.dart';
import 'package:pure_qr/src/format_info.dart';
import 'package:pure_qr/src/image.dart';
import 'package:pure_qr/src/info.dart';
import 'package:pure_qr/src/payload.dart';
import 'package:pure_qr/src/result_image_extractor.dart';

/// The text of a code and its parameters.
typedef CodeContent = ({String text, int version, ErrorCorrection ecc, int mask});

/// Decodes [modules], which have one pixel for each module and no border.
///
/// Throws an [Exception] if the size is not possible or if there are too many errors.
CodeContent readModules(Bitmap modules) {
  qrLog(() => 'QrDecoder.decodeBitmap(size: ${modules.width}x${modules.height})');
  final size = modules.height;
  if (size < 21 || size % 4 != 1 || size != modules.width) throw Exception('decode: invalid size=$size');

  final info = readCodeInfo(modules);
  final text = decodePayload(readData(modules, info), version: info.version);
  return (text: text, version: info.version, ecc: info.ecc, mask: info.mask);
}

/// Decodes a [code] that the detector found in [image].
///
/// Throws an [Exception] if the code has too many errors.
QrDecodeResult readCode(QrImage image, QrDecodeOptions options, DetectedCode code) {
  final (:text, :version, :ecc, :mask) = readModules(code.bits);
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
