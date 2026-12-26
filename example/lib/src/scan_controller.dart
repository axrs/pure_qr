import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_qr/pure_qr.dart';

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

/// Runs the camera, decodes its frames with pure_qr and pure_codes, and keeps the codes and the statistics.
class ScanController extends ChangeNotifier {
  /// The codes that the app read.
  final CaptureStore captured = CaptureStore();

  /// The measurements of the last frames.
  final ScanStats stats = ScanStats();

  ScanSettings _settings = const ScanSettings();
  CameraController? _camera;
  int _rotation = 90;
  QrWorker? _worker;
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
    final options = _settings.options;
    for (final resolution in frameSizes.keys) {
      final time = await measureDecodeTime(resolution, options);
      if (_isDisposed) return;
      _decodeTimes = {..._decodeTimes, resolution: time};
      _notify();
    }
    _isMeasuring = false;
    _notify();
  }

  /// Starts the worker and the camera.
  Future<void> start() async {
    _worker ??= await QrWorker.spawn();
    await _openCamera();
  }

  /// Stops the camera, for example when the app goes to the background. The worker stays.
  Future<void> pause() async {
    final camera = _camera;
    _camera = null;
    _notify();
    await camera?.dispose();
  }

  /// Uses [next] from the next frame. The statistics start again.
  void update(ScanSettings next) {
    if (next == _settings) return;
    final reopen = next.resolution != _settings.resolution;
    _settings = next;
    stats.reset();
    _notify();
    if (reopen) unawaited(_openCamera());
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

  Future<void> _openCamera() async {
    await pause();
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw CameraException('none', 'This device has no camera.');
      final description = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final camera = CameraController(
        description,
        _settings.resolution,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.yuv420,
      );
      await camera.initialize();
      await camera.lockCaptureOrientation(DeviceOrientation.portraitUp);
      await camera.startImageStream(_onFrame);
      _rotation = description.sensorOrientation;
      _isFlashOn = false;
      _camera = camera;
      _error = null;
    } on CameraException catch (error) {
      _error = error.description ?? error.code;
    }
    _notify();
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
    unawaited(_camera?.dispose());
    unawaited(_worker?.dispose());
    super.dispose();
  }
}
