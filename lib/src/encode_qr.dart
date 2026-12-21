import 'package:pure_qr/src/encoder.dart';
import 'package:pure_qr/src/info.dart';
import 'package:pure_qr/src/opts.dart';
import 'package:pure_qr/src/painter.dart';
import 'package:pure_qr/src/result.dart';
import 'package:pure_qr/src/segment.dart';
import 'package:pure_qr/src/symbol.dart';

/// Encodes [text] into a [QrSymbol].
///
/// The [opts] control the code. Without them, the code has medium error correction, the smallest encoding, the
/// smallest version and the best mask. Use [QrSymbol.toBitmap] for the modules with a quiet zone.
///
/// The result is a [QrFailure] in these conditions:
///
/// - [QrFailureReason.invalidOptions]: an option has a value that is not permitted.
/// - [QrFailureReason.unsupportedText]: the selected encoding cannot hold a character of [text].
/// - [QrFailureReason.textTooLong]: [text] does not fit in the selected version, or in version 40.
QrResult<QrSymbol> encodeQR({required String text, QrOpts? opts}) {
  final options = opts ?? const QrOpts();
  if (options.problem case final problem?) return QrFailure(.invalidOptions, problem);
  final encoding = options.encoding ?? QrInfo.detectType(text);
  final segment = Segment.encode(text, type: encoding, encoder: utf8ToBytes);
  if (segment == null) return QrFailure(.unsupportedText, 'the encoding ${encoding.name} cannot hold the text');
  final version = options.version ?? _smallestVersion(segment, options.ecc);
  if (version == null || !segment.fits(version: version, ecc: options.ecc)) {
    return QrFailure(.textTooLong, 'the text does not fit in version ${version ?? 40} with ${options.ecc.name} ecc');
  }
  final data = encodeBytes(segment, version: version, ecc: options.ecc);
  final (:code, :mask) = drawBestCode(version: version, ecc: options.ecc, data: data, maskIdx: options.mask);
  return QrSuccess(symbolOf(code, version: version, ecc: options.ecc, mask: mask));
}

/// Returns the smallest version that can hold [segment], or `null` if no version can hold it.
int? _smallestVersion(Segment segment, ErrorCorrection ecc) {
  for (var version = 1; version <= 40; version++) {
    if (segment.fits(version: version, ecc: ecc)) return version;
  }
  return null;
}
