import 'package:camera/camera.dart';
import 'package:pure_qr/pure_qr.dart';

/// The largest width or height of a result image, in pixels.
const _maxResultImageSize = 256;

/// The settings that a user can change while the camera runs.
class ScanSettings {
  /// Creates settings. The defaults read all the codes in a frame, one time for each text, in a worker isolate.
  const ScanSettings({
    this.multi = true,
    this.uniqueOnly = true,
    this.stopAtFirst = false,
    this.useWorker = true,
    this.resolution = ResolutionPreset.high,
    this.maxFramesPerSecond = 15,
    this.imageMode = QrResultImageMode.normalized,
  });

  /// If `true`, the app uses `decodeMulti`. If `false`, it uses `decode`, which reads one code.
  final bool multi;

  /// The value of [QrDecodeOptions.uniqueOnly].
  final bool uniqueOnly;

  /// The value of [QrDecodeOptions.stopAtFirst].
  final bool stopAtFirst;

  /// If `true`, a [QrWorker] decodes in a background isolate. If `false`, the main isolate decodes.
  final bool useWorker;

  /// The resolution of the camera.
  final ResolutionPreset resolution;

  /// The largest number of frames that the app decodes in one second.
  final int maxFramesPerSecond;

  /// The image that each result has.
  final QrResultImageMode imageMode;

  /// The options for the decoder.
  QrDecodeOptions get options => QrDecodeOptions(
    uniqueOnly: uniqueOnly,
    stopAtFirst: stopAtFirst,
    resultImage: QrResultImageOptions(
      mode: imageMode,
      // The camera gives brightness only, and each mode supports grayscale.
      format: QrResultImageFormat.grayscale,
      maxDimension: _maxResultImageSize,
    ),
  );

  /// The shortest time between the start of two decodes.
  Duration get minGap => Duration(microseconds: Duration.microsecondsPerSecond ~/ maxFramesPerSecond);

  /// A short text that names the settings, for example "Multi · unique · worker · 720p".
  String get label => [
    multi ? 'Multi' : 'Single',
    if (multi && uniqueOnly) 'unique',
    if (multi && stopAtFirst) 'stop at first',
    useWorker ? 'worker' : 'main isolate',
    resolutionLabels[resolution] ?? resolution.name,
  ].join(' · ');

  /// Returns a copy with the values that are not `null`.
  ScanSettings copyWith({
    bool? multi,
    bool? uniqueOnly,
    bool? stopAtFirst,
    bool? useWorker,
    ResolutionPreset? resolution,
    int? maxFramesPerSecond,
    QrResultImageMode? imageMode,
  }) => ScanSettings(
    multi: multi ?? this.multi,
    uniqueOnly: uniqueOnly ?? this.uniqueOnly,
    stopAtFirst: stopAtFirst ?? this.stopAtFirst,
    useWorker: useWorker ?? this.useWorker,
    resolution: resolution ?? this.resolution,
    maxFramesPerSecond: maxFramesPerSecond ?? this.maxFramesPerSecond,
    imageMode: imageMode ?? this.imageMode,
  );

  @override
  bool operator ==(Object other) =>
      other is ScanSettings &&
      other.multi == multi &&
      other.uniqueOnly == uniqueOnly &&
      other.stopAtFirst == stopAtFirst &&
      other.useWorker == useWorker &&
      other.resolution == resolution &&
      other.maxFramesPerSecond == maxFramesPerSecond &&
      other.imageMode == imageMode;

  @override
  int get hashCode => Object.hash(multi, uniqueOnly, stopAtFirst, useWorker, resolution, maxFramesPerSecond, imageMode);
}

/// The resolutions that the settings offer, with their names.
const resolutionLabels = {
  ResolutionPreset.medium: '480p',
  ResolutionPreset.high: '720p',
  ResolutionPreset.veryHigh: '1080p',
  ResolutionPreset.max: 'Max',
};
