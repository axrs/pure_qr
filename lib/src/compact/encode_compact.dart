import 'dart:math' as math;

import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/compact/compact_format.dart';
import 'package:pure_qr/src/compact/compact_layout.dart';
import 'package:pure_qr/src/compact/compact_symbol.dart';
import 'package:pure_qr/src/compact/compact_version.dart';
import 'package:pure_qr/src/compact/compact_words.dart';
import 'package:pure_qr/src/encoder.dart';
import 'package:pure_qr/src/info.dart';
import 'package:pure_qr/src/masks.dart';
import 'package:pure_qr/src/result.dart';
import 'package:pure_qr/src/segment.dart';

/// Encodes [text] into a Micro QR code, for a short text on a small area: a maximum of 35 digits, 21 capitals or 15 bytes.
///
/// Without the [ecc], the code has the smallest size, and the highest level that fits in it. The [version] is from 1 to 4,
/// for the sizes M1 to M4, and the [mask] is from 0 to 3. Without them, the function selects the best values.
///
/// M1 has only digits, and M2 has only digits, capitals and the marks of [EncodingType.alphanumeric]. A code cannot have
/// the level [ErrorCorrection.high], and only M4 has the level [ErrorCorrection.quartile].
///
/// The result is a [QrFailure] with [QrFailureReason.invalidOptions] if a value is not permitted, and with
/// [QrFailureReason.textTooLong] if the text does not fit.
QrResult<CompactQrSymbol> encodeMicroQr({required String text, ErrorCorrection? ecc, int? version, int? mask}) {
  if (version != null && (version < 1 || version > kMicroVersions.length)) {
    return QrFailure(.invalidOptions, 'version is $version, but it must be 1 to ${kMicroVersions.length}');
  }
  if (mask != null && (mask < 0 || mask >= microMaskCount)) {
    return QrFailure(.invalidOptions, 'mask is $mask, but it must be 0 to ${microMaskCount - 1}');
  }
  final versions = version == null ? kMicroVersions : [kMicroVersions[version - 1]];
  return _encode(text, versions, ecc: ecc, masks: mask == null ? [0, 1, 2, 3] : [mask]);
}

/// Encodes [text] into an rMQR code, for a long and low area: a maximum of 361 digits, 219 capitals or 150 bytes.
///
/// The [height] is 7, 9, 11, 13, 15 or 17 modules, and the [width] is 27, 43, 59, 77, 99 or 139 modules. The width 27 is
/// only for the heights 11 and 13. Without them, the code has the size with the smallest area.
///
/// The [ecc] is [ErrorCorrection.medium] or [ErrorCorrection.high]. Without it, the code has the highest level that fits in
/// the smallest size.
///
/// The result is a [QrFailure] with [QrFailureReason.invalidOptions] if a value is not permitted, and with
/// [QrFailureReason.textTooLong] if the text does not fit.
QrResult<CompactQrSymbol> encodeRmqr({required String text, ErrorCorrection? ecc, int? height, int? width}) {
  final versions = [
    for (final version in kRectangularVersions)
      if ((height ?? version.height) == version.height && (width ?? version.width) == version.width) version,
  ]..sort((a, b) => (a.width * a.height).compareTo(b.width * b.height));
  if (versions.isEmpty) return QrFailure(.invalidOptions, 'an rMQR code cannot have the size ${width}x$height');
  return _encode(text, versions, ecc: ecc, masks: const [0]);
}

/// Encodes [text] in the first of the [versions] in which it fits.
QrResult<CompactQrSymbol> _encode(
  String text,
  List<CompactVersion> versions, {
  required ErrorCorrection? ecc,
  required List<int> masks,
}) {
  if (ecc != null && !versions.any((version) => version.levels.containsKey(ecc))) {
    return QrFailure(.invalidOptions, 'these sizes do not have the error correction ${ecc.name}');
  }
  final segment = Segment.encode(text, type: QrInfo.detectType(text), encoder: utf8ToBytes);
  if (segment == null) return const QrFailure(.unsupportedText);
  for (final version in versions) {
    for (final level in version.levels.keys.toList().reversed) {
      if ((ecc != null && level != ecc) || !fitsCompact(segment, version, level)) continue;
      final bits = compactBitsOf(segment, version, level);
      final codes = [for (final mask in masks) _draw(bits, (version: version, ecc: level, mask: mask))];
      final best = codes.reduce((a, b) => _scoreOf(b) > _scoreOf(a) ? b : a);
      return QrSuccess(CompactQrSymbol(best, format: version.format, name: version.name, ecc: level));
    }
  }
  return const QrFailure(.textTooLong, 'the text does not fit in the permitted sizes');
}

/// Returns the modules of a code.
Bitmap _draw(List<int> bits, CompactInfo info) {
  final layout = CompactLayout.of(info.version);
  final CompactVersion(:width, :height, :format) = info.version;
  final code = Bitmap(width: width, height: height)
    ..rectFn(
      c: (x: 0, y: 0),
      size: (width: width, height: height),
      fn: (point, _) => layout.colorAt(point.x, point.y) ?? false,
    );
  for (final (copy, word) in formatWordsOf(info).indexed) {
    final modules = layout.formatCopies[copy];
    for (final (i, (:x, :y)) in modules.indexed) {
      code.set(x: x, y: y, v: (word >> (modules.length - 1 - i)).isOdd);
    }
  }
  final pattern = patterns[qrMaskOf(format, info.mask)];
  for (final (i, (:x, :y)) in layout.positions.indexed) {
    code.set(x: x, y: y, v: (i < bits.length && bits[i] == 1) != pattern(x, y));
  }
  return code;
}

/// Returns the score of a mask of a Micro QR code. The best mask has many dark modules in the last column and row, because
/// these sides have no pattern.
int _scoreOf(Bitmap code) {
  final last = code.width - 1;
  if (code.height != code.width) return 0;
  var (right, bottom) = (0, 0);
  for (var i = 1; i <= last; i++) {
    if (code.get(x: last, y: i)) right++;
    if (code.get(x: i, y: last)) bottom++;
  }
  return math.min(right, bottom) * 16 + math.max(right, bottom);
}
