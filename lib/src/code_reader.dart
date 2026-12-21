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

/// The text of a code and its parameters: the version, the error correction level and the mask.
typedef QrCodeContent = ({String text, int version, ErrorCorrection ecc, int mask});

/// Decodes [modules], which have one pixel for each module and no border.
///
/// Returns `null` if the size is not possible or if there are too many errors.
QrCodeContent? readModules(Bitmap modules) {
  qrLog(() => 'QrDecoder.decodeBitmap(size: ${modules.width}x${modules.height})');
  if (!hasCodeSize(modules)) return null;
  final info = readCodeInfo(modules);
  if (info == null) return null;
  final data = readData(modules, info);
  if (data == null) return null;
  final text = decodePayload(data, version: info.version);
  return text == null ? null : (text: text, version: info.version, ecc: info.ecc, mask: info.mask);
}

/// Returns `true` if [modules] is a square with the size of a version.
bool hasCodeSize(Bitmap modules) {
  final size = modules.height;
  return size >= 21 && size <= 177 && size % 4 == 1 && size == modules.width;
}

/// Decodes a [code] that the detector found in [image].
///
/// Returns `null` if the code has too many errors.
QrDecodeResult? readCode(QrImage image, QrDecodeOptions options, DetectedCode code) {
  final content = readModules(code.bits);
  if (content == null) return null;
  final (:text, :version, :ecc, :mask) = content;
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
