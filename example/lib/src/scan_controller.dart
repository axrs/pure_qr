import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_qr/pure_qr.dart';

import 'camera_switch.dart';
import 'captured.dart';
import 'engine.dart';
import 'found_code.dart';
import 'frame.dart';
import 'settings.dart';
import 'stats.dart';
import 'sweep/lens.dart';
import 'sweep/phone_motion.dart';
import 'sweep/sweep_tracker.dart';
import 'timing.dart';

/// Returns the text for the user when the camera does not start.
String cameraMessageOf(CameraException error) => switch (error.code) {
  'CameraAccessDenied' ||
  'CameraAccessDeniedWithoutPrompt' ||
  'CameraAccessRestricted' => 'The app needs the camera to scan codes. Allow it in the settings of the phone.',
  'none' => 'This device has no camera.',
  _ => 'The camera did not start. Another app possibly uses it.',
};

/// Runs the camera, decodes its frames with pure_qr and pure_codes, and keeps the codes and the statistics.
class ScanController extends ChangeNotifier {
  /// The codes that the app read.
  final CaptureStore captured = CaptureStore();

  /// The measurements of the last frames.
  final ScanStats stats = ScanStats();

  ScanSettings _settings = const ScanSettings();
  CameraController? _camera;
  bool _isStarted = false;
  late final CameraSwitch<CameraController, ResolutionPreset> _switch = CameraSwitch(
    open: _openCamera,
    close: (camera) => camera.dispose(),
    onChange: (camera) {
      _camera = camera;
      _notify();
    },
  );
  int _rotation = 90;
  QrWorker? _worker;
  Future<QrWorker>? _spawn;

  /// Decodes the frames of the video mode when the app does not use the worker.
  final QrVideoDecoder _video = QrVideoDecoder();
  List<FoundCode> _inView = const [];
  Size _frameSize = Size.zero;
  String? _error;
  bool _isBusy = false;
  bool _isDisposed = false;
  bool _isFlashOn = false;
  bool _isMeasuring = false;
  Map<ResolutionPreset, Duration> _decodeTimes = const {};
  SweepTracker? _sweep;
  StreamSubscription<PhoneTurn>? _turns;
  double _focal = defaultFocal;
  DateTime _lastStart = DateTime.fromMillisecondsSinceEpoch(0);

  /// The settings now.
  ScanSettings get settings => _settings;

  /// The camera, or `null` while it starts.
  CameraController? get camera => _camera;

  /// The clockwise angle that makes a frame upright.
  int get rotation => _rotation;

  /// The codes of the last decoded frame.
  List<FoundCode> get inView => _inView;

  /// The size of the last decoded frame.
  Size get frameSize => _frameSize;

  /// A message for the user if the camera cannot start, or `null`.
  String? get error => _error;

  /// If `true`, the flash is on.
  bool get isFlashOn => _isFlashOn;

  /// If `true`, [measureDecodeTimes] runs, and the app does not decode the frames of the camera.
  bool get isMeasuring => _isMeasuring;

  /// The median decode time of a test frame at each resolution, from the last [measureDecodeTimes].
  Map<ResolutionPreset, Duration> get decodeTimes => _decodeTimes;

  /// Measures the decode time of a test frame at each resolution, with the decode options of the settings now.
  ///
  /// The app does not decode the frames of the camera during the measurement. Thus the two do not use the processor at
  /// the same time.
  Future<void> measureDecodeTimes() async {
    if (_isMeasuring) return;
    _isMeasuring = true;
    _decodeTimes = const {};
    _notify();
    final settings = _settings;
    for (final resolution in frameSizes.keys) {
      final time = await measureDecodeTime(resolution, settings.options, isVideo: settings.isVideo);
      if (_isDisposed) return;
      _decodeTimes = {..._decodeTimes, resolution: time};
      _notify();
    }
    _isMeasuring = false;
    _notify();
  }

  /// Starts the worker and the camera.
  Future<void> start() async {
    _isStarted = true;
    // The app can start again before the first worker is ready.
    _worker = await (_spawn ??= QrWorker.spawn());
    if (_isDisposed) return unawaited(_worker?.dispose());
    if (!_isStarted) return;
    await _switch.request(_settings.resolution);
  }

  /// Stops the camera, for example when the app goes to the background. The worker stays.
  Future<void> pause() {
    _isStarted = false;
    return _switch.request(null);
  }

  /// Uses [next] from the next frame. The statistics start again.
  void update(ScanSettings next) {
    if (next == _settings) return;
    final reopen = next.resolution != _settings.resolution;
    _settings = next;
    stats.reset();
    _notify();
    if (reopen && _isStarted) unawaited(_switch.request(next.resolution));
  }

  /// Turns the flash on or off.
  Future<void> toggleFlash() async {
    final camera = _camera;
    if (camera == null) return;
    _isFlashOn = !_isFlashOn;
    await camera.setFlashMode(_isFlashOn ? FlashMode.torch : FlashMode.off);
    _notify();
  }

  /// Removes the captured codes.
  void clearCaptured() {
    captured.clear();
    _notify();
  }

  /// Saves the statistics now, to compare them with other settings.
  void saveRun() {
    stats.saveRun(_settings.label);
    _notify();
  }

  /// Removes the frames of the statistics.
  void resetStats() {
    stats.reset();
    _notify();
  }

  /// Starts to follow the camera, to keep the position of each code. Call [stopSweep] at the end.
  ///
  /// During a sweep, the app reads all the codes in a frame, also two with the same text, and makes no result images.
  SweepTracker startSweep() {
    final tracker = _sweep = SweepTracker();
    _turns = phoneTurns().listen(
      (read) => tracker.addTurn(read.turn, at: read.at),
      // A phone with no gyroscope can still follow the picture.
      onError: (Object _) {},
    );
    unawaited(focalOfCamera().then((focal) => _focal = focal));
    return tracker;
  }

  /// Stops the sweep and its sensor.
  Future<void> stopSweep() async {
    final (tracker, turns) = (_sweep, _turns);
    _sweep = null;
    _turns = null;
    await turns?.cancel();
    tracker?.dispose();
  }

  Future<CameraController?> _openCamera(ResolutionPreset resolution) async {
    CameraController? camera;
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw CameraException('none', 'This device has no camera.');
      final description = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      camera = CameraController(description, resolution, enableAudio: false, imageFormatGroup: ImageFormatGroup.yuv420);
      await camera.initialize();
      await camera.lockCaptureOrientation(DeviceOrientation.portraitUp);
      await camera.startImageStream(_onFrame);
      _rotation = description.sensorOrientation;
      _isFlashOn = false;
      _error = null;
      return camera;
    } on CameraException catch (error) {
      debugPrint('The camera did not start: $error');
      _error = cameraMessageOf(error);
      // A camera that did not start completely still uses the hardware.
      await camera?.dispose();
      _notify();
      return null;
    }
  }

  void _onFrame(CameraImage image) {
    final now = DateTime.now();
    final frame = lumaFrameOf(image);
    final size = Size(frame.width.toDouble(), frame.height.toDouble());
    _sweep?.addFrame(
      frame,
      lens: Lens(frameSize: size, rotation: _rotation, focal: _focal),
      at: now,
    );
    if (_isBusy || _isMeasuring || now.difference(_lastStart) < _settings.minGap) return;
    _isBusy = true;
    _lastStart = now;
    // The decode reads the buffer of the camera before its first await, so the buffer is still valid.
    unawaited(_decode(frame, now));
  }

  Future<void> _decode(LumaFrame frame, DateTime at) async {
    final sweep = _sweep;
    final settings = sweep == null ? _settings : _settings.forSweep;
    try {
      final (:results, :copy, :decode) = await decodeFrame(
        frame,
        settings,
        worker: settings.useWorker ? _worker : null,
        video: _video,
      );
      if (_isDisposed) return;
      final decodeMs = decode.inMicroseconds / Duration.microsecondsPerMillisecond;
      _frameSize = Size(frame.width.toDouble(), frame.height.toDouble());
      _inView = results;
      final added = identical(sweep, _sweep) ? sweep?.addFound(results, at: at) : null;
      if (added != null && added.isNotEmpty) unawaited(HapticFeedback.mediumImpact());
      captured.addAll(results, at: at, decodeMs: decodeMs);
      if (sweep == null && settings == _settings) {
        final copyMs = copy.inMicroseconds / Duration.microsecondsPerMillisecond;
        stats.add((at: at, copyMs: copyMs, decodeMs: decodeMs, codes: results.length));
      }
      _notify();
    } finally {
      _isBusy = false;
    }
  }

  void _notify() {
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    unawaited(stopSweep());
    unawaited(_switch.request(null));
    unawaited(_worker?.dispose());
    super.dispose();
  }
}
