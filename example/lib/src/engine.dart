import 'dart:isolate';
import 'dart:ui';

import 'package:pure_codes/pure_codes.dart' as codes;
import 'package:pure_qr/pure_qr.dart';

import 'code_type.dart';
import 'found_code.dart';
import 'frame.dart';
import 'settings.dart';

/// The codes in one frame, and the time of each step.
typedef FrameResult = ({List<FoundCode> results, Duration copy, Duration decode});

/// Decodes [frame] with [settings]. If [worker] is not `null`, the worker decodes the QR codes, and a different isolate
/// decodes the other kinds at the same time.
///
/// If the settings have the video mode, the worker or [video] decodes the QR codes as the next frame of a video.
///
/// The function reads the bytes of [frame] before its first `await`. Thus the caller can give the buffer of the camera.
Future<FrameResult> decodeFrame(
  LumaFrame frame,
  ScanSettings settings, {
  QrWorker? worker,
  QrVideoDecoder? video,
}) async {
  final watch = Stopwatch()..start();
  final image = lumaImageOf(frame, copy: worker != null);
  final copy = watch.elapsed;
  final others = settings.types.difference(const {CodeType.qr});
  final found = await Future.wait([
    if (settings.types.contains(CodeType.qr)) _qrCodesOf(image, settings, worker: worker, video: video),
    if (others.isNotEmpty) _othersOf(image, others, stopAtFirst: settings.stopAtFirst, inBackground: worker != null),
  ]);
  watch.stop();
  return (results: _selected(found.expand((codes) => codes), settings), copy: copy, decode: watch.elapsed - copy);
}

/// Returns the codes that the settings permit: only the first one, or one for each text.
List<FoundCode> _selected(Iterable<FoundCode> found, ScanSettings settings) {
  if (settings.stopAtFirst) return found.take(1).toList();
  if (!settings.uniqueOnly) return found.toList();
  final keys = <String>{};
  return [
    for (final code in found)
      if (keys.add(code.key)) code,
  ];
}

Future<List<FoundCode>> _qrCodesOf(
  QrImage image,
  ScanSettings settings, {
  required QrWorker? worker,
  required QrVideoDecoder? video,
}) async {
  final options = settings.options;
  final result = switch (worker) {
    final worker? when settings.isVideo => await worker.decodeFrame(image, options: options),
    final worker? => await worker.decode(image, options: options),
    null when settings.isVideo => (video ?? QrVideoDecoder()).decode(image, options: options),
    null => QrDecoder.decode(image, options: options),
  };
  return switch (result) {
    QrSuccess(:final value) => value.map(FoundCode.ofQr).toList(),
    // The frame is too small, a newer frame replaced it, or the worker stopped. The frame then has no code to show.
    QrFailure() => const [],
  };
}

Future<List<FoundCode>> _othersOf(
  QrImage image,
  Set<CodeType> types, {
  required bool stopAtFirst,
  required bool inBackground,
}) async => inBackground
    ? Isolate.run(() => decodeOthers(image, types, stopAtFirst: stopAtFirst))
    : decodeOthers(image, types, stopAtFirst: stopAtFirst);

/// Reads the codes of the kinds [types] in [image]. The function does not read the usual QR codes.
List<FoundCode> decodeOthers(QrImage image, Set<CodeType> types, {bool stopAtFirst = false}) {
  final compact = {
    if (types.contains(CodeType.microQr)) CompactQrFormat.micro,
    if (types.contains(CodeType.rmqr)) CompactQrFormat.rectangular,
  };
  final formats = {for (final type in types) ?type.format};
  return [
    if (compact.isNotEmpty)
      for (final result
          in CompactQrDecoder.decode(image, formats: compact, stopAtFirst: stopAtFirst).valueOrNull ??
              const <CompactQrResult>[])
        FoundCode(
          type: result.format == CompactQrFormat.micro ? CodeType.microQr : CodeType.rmqr,
          text: result.text,
          corners: _offsetsOf(result.corners),
        ),
    if (formats.isNotEmpty)
      for (final result
          in codes.CodeDecoder.decode(_codeImageOf(image), formats: formats, stopAtFirst: stopAtFirst).valueOrNull ??
              const <codes.ScannedCode>[])
        FoundCode(
          type: CodeType.values.firstWhere((type) => type.format == result.format),
          text: result.text,
          corners: _offsetsOf(result.corners),
        ),
  ];
}

List<Offset> _offsetsOf(List<({double x, double y})> points) => [for (final point in points) Offset(point.x, point.y)];

/// Returns the same pixels as an image of pure_codes. The frames of the app are always grayscale.
codes.CodeImage _codeImageOf(QrImage image) => codes.CodeImage(
  width: image.width,
  height: image.height,
  data: image.data,
  format: codes.ImageFormat.grayscale,
  bytesPerRow: image.bytesPerRow,
);
