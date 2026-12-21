import 'package:camera/camera.dart';
import 'package:pure_qr/pure_qr.dart';

/// The largest width or height of a result image, in pixels.
const _maxResultImageSize = 256;

/// The value of [ScanSettings.maxFramesPerSecond] that has no limit. Then the app decodes the next frame when the last
/// decode ends.
const autoFramesPerSecond = 0;

/// The limit of frames that the app uses when the user turns off [autoFramesPerSecond].
const defaultFramesPerSecond = 15;

/// The settings that a user can change while the camera runs.
class ScanSettings {
  /// Creates settings. The defaults read all the codes in a frame, one time for each text, in a worker isolate, as
  /// fast as the phone can.
  const ScanSettings({
    this.uniqueOnly = true,
    this.stopAtFirst = false,
    this.useWorker = true,
    this.resolution = ResolutionPreset.high,
    this.maxFramesPerSecond = autoFramesPerSecond,
    this.imageMode = QrResultImageMode.normalized,
  });

  /// The value of [QrDecodeOptions.uniqueOnly].
  final bool uniqueOnly;

  /// The value of [QrDecodeOptions.stopAtFirst].
  final bool stopAtFirst;

  /// If `true`, a [QrWorker] decodes in a background isolate. If `false`, the main isolate decodes.
  final bool useWorker;

  /// The resolution of the camera.
  final ResolutionPreset resolution;

  /// The largest number of frames that the app decodes in one second, or [autoFramesPerSecond] for no limit.
  final int maxFramesPerSecond;

  /// If `true`, the app decodes the next frame when the last decode ends.
  bool get isAutoFramesPerSecond => maxFramesPerSecond <= autoFramesPerSecond;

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
  Duration get minGap => isAutoFramesPerSecond
      ? Duration.zero
      : Duration(microseconds: Duration.microsecondsPerSecond ~/ maxFramesPerSecond);

  /// A short text that names the settings, for example "All codes · unique · worker · 720p".
  String get label => [
    stopAtFirst ? 'First code' : 'All codes',
    if (!stopAtFirst && uniqueOnly) 'unique',
    useWorker ? 'worker' : 'main isolate',
    resolutionLabels[resolution] ?? resolution.name,
  ].join(' · ');

  /// Returns a copy with the values that are not `null`.
  ScanSettings copyWith({
    bool? uniqueOnly,
    bool? stopAtFirst,
    bool? useWorker,
    ResolutionPreset? resolution,
    int? maxFramesPerSecond,
    QrResultImageMode? imageMode,
  }) => ScanSettings(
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
      other.uniqueOnly == uniqueOnly &&
      other.stopAtFirst == stopAtFirst &&
      other.useWorker == useWorker &&
      other.resolution == resolution &&
      other.maxFramesPerSecond == maxFramesPerSecond &&
      other.imageMode == imageMode;

  @override
  int get hashCode => Object.hash(uniqueOnly, stopAtFirst, useWorker, resolution, maxFramesPerSecond, imageMode);
}

/// The resolutions that the settings offer, with their names.
const resolutionLabels = {
  ResolutionPreset.medium: '480p',
  ResolutionPreset.high: '720p',
  ResolutionPreset.veryHigh: '1080p',
  ResolutionPreset.max: 'Max',
};
