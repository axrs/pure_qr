import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart' show setEquals;
import 'package:pure_qr/pure_qr.dart';

import 'code_type.dart';

/// The largest width or height of a result image, in pixels.
const _maxResultImageSize = 256;

/// The value of [ScanSettings.maxFramesPerSecond] that has no limit. Then the app decodes the next frame when the last
/// decode ends.
const autoFramesPerSecond = 0;

/// The limit of frames that the app uses when the user turns off [autoFramesPerSecond].
const defaultFramesPerSecond = 15;

/// The settings that a user can change while the camera runs.
class ScanSettings {
  /// Creates settings. The defaults read all the QR codes in a frame, one time for each text, in a worker isolate, as
  /// fast as the phone can.
  const ScanSettings({
    this.types = const {CodeType.qr},
    this.uniqueOnly = true,
    this.stopAtFirst = false,
    this.useWorker = true,
    this.isVideo = true,
    this.resolution = ResolutionPreset.high,
    this.maxFramesPerSecond = autoFramesPerSecond,
    this.imageMode = QrResultImageMode.normalized,
  });

  /// The kinds of code that the app looks for. More kinds need more time for each frame.
  final Set<CodeType> types;

  /// The value of [QrDecodeOptions.uniqueOnly].
  final bool uniqueOnly;

  /// The value of [QrDecodeOptions.stopAtFirst].
  final bool stopAtFirst;

  /// If `true`, a [QrWorker] decodes in a background isolate. If `false`, the main isolate decodes.
  final bool useWorker;

  /// If `true`, the app divides the slow searches for QR codes between the frames, as [QrVideoDecoder] does. If `false`,
  /// each frame gets all the searches, as in [QrDecoder.decode]. The other kinds of code do not use this value.
  final bool isVideo;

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

  /// The same settings, with the values that a sweep over many codes needs.
  ScanSettings get forSweep =>
      copyWith(uniqueOnly: false, stopAtFirst: false, useWorker: true, imageMode: QrResultImageMode.none);

  /// The shortest time between the start of two decodes.
  Duration get minGap => isAutoFramesPerSecond
      ? Duration.zero
      : Duration(microseconds: Duration.microsecondsPerSecond ~/ maxFramesPerSecond);

  /// A short text that names the settings, for example "All codes · unique · worker · video · 720p". If the app looks
  /// for other kinds than the QR code, the text starts with them.
  String get label => [
    if (!setEquals(types, const {CodeType.qr})) typesLabel,
    stopAtFirst ? 'First code' : 'All codes',
    if (!stopAtFirst && uniqueOnly) 'unique',
    useWorker ? 'worker' : 'main isolate',
    if (isVideo) 'video',
    resolutionLabels[resolution] ?? resolution.name,
  ].join(' · ');

  /// The kinds of code as a short text, for example "EAN-13" or "5 kinds".
  String get typesLabel => switch (types.length) {
    0 => 'No kinds',
    1 => types.single.label,
    final count => '$count kinds',
  };

  /// Returns a copy with the values that are not `null`.
  ScanSettings copyWith({
    Set<CodeType>? types,
    bool? uniqueOnly,
    bool? stopAtFirst,
    bool? useWorker,
    bool? isVideo,
    ResolutionPreset? resolution,
    int? maxFramesPerSecond,
    QrResultImageMode? imageMode,
  }) => ScanSettings(
    types: types ?? this.types,
    uniqueOnly: uniqueOnly ?? this.uniqueOnly,
    stopAtFirst: stopAtFirst ?? this.stopAtFirst,
    useWorker: useWorker ?? this.useWorker,
    isVideo: isVideo ?? this.isVideo,
    resolution: resolution ?? this.resolution,
    maxFramesPerSecond: maxFramesPerSecond ?? this.maxFramesPerSecond,
    imageMode: imageMode ?? this.imageMode,
  );

  @override
  bool operator ==(Object other) =>
      other is ScanSettings &&
      setEquals(other.types, types) &&
      other.uniqueOnly == uniqueOnly &&
      other.stopAtFirst == stopAtFirst &&
      other.useWorker == useWorker &&
      other.isVideo == isVideo &&
      other.resolution == resolution &&
      other.maxFramesPerSecond == maxFramesPerSecond &&
      other.imageMode == imageMode;

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(types),
    uniqueOnly,
    stopAtFirst,
    useWorker,
    isVideo,
    resolution,
    maxFramesPerSecond,
    imageMode,
  );
}

/// The resolutions that the settings offer, with their names.
const resolutionLabels = {
  ResolutionPreset.medium: '480p',
  ResolutionPreset.high: '720p',
  ResolutionPreset.veryHigh: '1080p',
  ResolutionPreset.max: 'Max',
};
