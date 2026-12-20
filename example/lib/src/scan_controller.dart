import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_qr/pure_qr.dart' hide Point, Size;

import 'captured.dart';
import 'engine.dart';
import 'frame.dart';
import 'settings.dart';
import 'stats.dart';

/// Runs the camera, decodes its frames with pure_qr, and keeps the codes and the statistics.
class ScanController extends ChangeNotifier {
  /// The codes that the app read.
  final CaptureStore captured = CaptureStore();

  /// The measurements of the last frames.
  final ScanStats stats = ScanStats();

  ScanSettings _settings = const ScanSettings();
  CameraController? _camera;
  int _rotation = 90;
  QrWorker? _worker;
  List<QrDecodeResult> _inView = const [];
  Size _frameSize = Size.zero;
  String? _error;
  bool _isBusy = false;
  bool _isDisposed = false;
  bool _isFlashOn = false;
  DateTime _lastStart = DateTime.fromMillisecondsSinceEpoch(0);

  /// The settings now.
  ScanSettings get settings => _settings;

  /// The camera, or `null` while it starts.
  CameraController? get camera => _camera;

  /// The clockwise angle that makes a frame upright.
  int get rotation => _rotation;

  /// The codes of the last decoded frame.
  List<QrDecodeResult> get inView => _inView;

  /// The size of the last decoded frame.
  Size get frameSize => _frameSize;

  /// A message for the user if the camera cannot start, or `null`.
  String? get error => _error;

  /// If `true`, the flash is on.
  bool get isFlashOn => _isFlashOn;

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
    if (_isBusy || now.difference(_lastStart) < _settings.minGap) return;
    _isBusy = true;
    _lastStart = now;
    // The decode reads the buffer of the camera before its first await, so the buffer is still valid.
    unawaited(_decode(lumaFrameOf(image), now));
  }

  Future<void> _decode(LumaFrame frame, DateTime at) async {
    final settings = _settings;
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
      captured.addAll(results, at: at, decodeMs: decodeMs);
      if (settings == _settings) {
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
    unawaited(_camera?.dispose());
    unawaited(_worker?.dispose());
    super.dispose();
  }
}
