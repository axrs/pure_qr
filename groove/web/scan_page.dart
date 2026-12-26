import 'dart:async';
import 'dart:js_interop';
import 'dart:math';
import 'dart:typed_data';

import 'package:groove/groove.dart';
import 'package:web/web.dart' as web;

import 'create_page.dart';
import 'dom.dart';
import 'scan_message.dart';
import 'voice.dart';

/// The page that reads a disc from the camera or from a photo.
final class ScanPage {
  final _video = byId<web.HTMLVideoElement>('video');
  final _shot = byId<web.HTMLCanvasElement>('shot');
  final _guide = byId<web.HTMLElement>('guide');
  final _camera = byId<web.HTMLButtonElement>('camera');
  final _status = byId<web.HTMLElement>('scan-status');
  final _photo = byId<web.HTMLInputElement>('photo');
  final _worker = web.Worker('worker.dart.js'.toJS);

  web.MediaStream? _stream;
  Completer<GrooveReading>? _answer;

  /// Connects the controls.
  void init() {
    _worker
      ..addEventListener(
        'message',
        ((web.MessageEvent event) => _finish((event.data as ReadingMessage).toReading())).toJS,
      )
      ..addEventListener('error', ((web.Event _) => _finish(const GrooveMissing())).toJS);
    on(_photo, 'change', (_) {
      final file = _photo.files?.item(0);
      if (file != null) unawaited(_readPhoto(file));
      _photo.value = '';
    });
    _camera.hidden = (!hasDevices).toJS;
    on(_camera, 'click', (_) => _stream == null ? unawaited(_start()) : stop());
    on(web.window, 'pagehide', (_) => stop());
  }

  void _finish(GrooveReading reading) {
    final answer = _answer;
    _answer = null;
    answer?.complete(reading);
  }

  void _say(String text, {bool isBad = false}) {
    if (_status.textContent != text) _status.textContent = text;
    _status.classList.toggle('bad', isBad);
  }

  Future<GrooveReading> _read(web.HTMLCanvasElement canvas) async {
    await _answer?.future;
    final answer = _answer = Completer();
    final context = canvas.getContext('2d')! as web.CanvasRenderingContext2D;
    final pixels = context.getImageData(0, 0, canvas.width, canvas.height).data.toDart;
    final buffer = Uint8List.sublistView(pixels).buffer.toJS;
    _worker.postMessage(PictureMessage(pixels: buffer, width: canvas.width, height: canvas.height), [buffer].toJS);
    return answer.future;
  }

  Future<void> _readPhoto(web.File file) async {
    stop();
    _say('Reading the photo…');
    try {
      final image = await web.window.createImageBitmap(file).toDart;
      // More pixels than this do not help, and phones have a limit for a canvas.
      final scale = min(1.0, 3400 / max(image.width, image.height));
      _shot
        ..width = (image.width * scale).round()
        ..height = (image.height * scale).round();
      (_shot.getContext('2d')! as web.CanvasRenderingContext2D)
        ..imageSmoothingQuality = 'high'
        ..drawImage(image, 0, 0, _shot.width, _shot.height);
      _guide.hidden = true.toJS;
      _show(await _read(_shot), isPhoto: true);
    } catch (error) {
      web.console.error('$error'.toJS);
      _say('This file is not a picture that the browser can open.', isBad: true);
    }
  }

  Future<void> _start() async {
    _camera.disabled = true;
    try {
      final stream = await web.window.navigator.mediaDevices.getUserMedia(_constraints).toDart;
      _stream = stream;
      _video
        ..srcObject = stream
        ..hidden = false.toJS;
      _shot.hidden = true.toJS;
      _guide.hidden = false.toJS;
      await _video.play().toDart;
      _camera.textContent = 'Stop the camera';
      _say('Fill the circle with the disc.');
      unawaited(_watch(stream));
    } catch (error) {
      web.console.error('$error'.toJS);
      stop();
      _say('The live camera is not available here. Take a photo instead.', isBad: true);
    } finally {
      _camera.disabled = false;
    }
  }

  web.MediaStreamConstraints get _constraints => web.MediaStreamConstraints(
    video: web.MediaTrackConstraints(
      facingMode: 'environment'.toJS,
      width: web.ConstrainULongRange(ideal: 3840),
      height: web.ConstrainULongRange(ideal: 2160),
    ),
  );

  /// Reads one frame after the other, until a disc is read or the camera stops.
  Future<void> _watch(web.MediaStream stream) async {
    final frame = web.HTMLCanvasElement();
    while (_stream == stream) {
      final side = min(_video.videoWidth, _video.videoHeight);
      if (side == 0) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        continue;
      }
      final size = min(side, 2000);
      frame
        ..width = size
        ..height = size;
      final left = (_video.videoWidth - side) / 2;
      final top = (_video.videoHeight - side) / 2;
      final options = web.CanvasRenderingContext2DSettings(willReadFrequently: true);
      (frame.getContext('2d', options)! as web.CanvasRenderingContext2D).drawImage(
        _video,
        left,
        top,
        side,
        side,
        0,
        0,
        size,
        size, //
      );
      final reading = await _read(frame);
      if (_stream != stream) return;
      _show(reading, isPhoto: false);
      if (reading is GrooveRead) return stop();
    }
  }

  /// Stops the camera.
  void stop() {
    final stream = _stream;
    if (stream == null) return;
    _stream = null;
    for (final track in stream.getTracks().toDart) {
      track.stop();
    }
    _video
      ..srcObject = null
      ..hidden = true.toJS;
    _shot.hidden = false.toJS;
    _camera.textContent = 'Start live camera';
  }

  void _show(GrooveReading reading, {required bool isPhoto}) {
    switch (reading) {
      case GrooveRead(:final message, :final size):
        _say('Read a disc with the ${size.label.toLowerCase()} line.');
        byId<web.HTMLElement>('results').prepend(_resultOf(message));
      case GrooveUnclear(:final pixels):
        final isSmall = pixels < 850;
        _say(
          isSmall
              ? 'Found the disc, but it is too small in the picture. Move closer.'
              : 'Found the disc, but the line is not sharp. Hold still and add light. If it stays, print it larger.',
          isBad: isPhoto,
        );
      case GrooveMissing():
        _say(
          isPhoto
              ? 'No disc found. The whole black ring and the center dot must be in the picture.'
              : 'Fill the circle with the disc.',
          isBad: isPhoto,
        );
    }
  }

  web.HTMLElement _resultOf(GrooveMessage message) {
    final row = element('div', className: 'row');
    void add(String text, void Function(web.HTMLButtonElement button) action) {
      final button =
          element('button', className: row.childElementCount == 0 ? 'main' : null, text: text) as web.HTMLButtonElement;
      button.type = 'button';
      on(button, 'click', (_) => action(button));
      row.append(button);
    }

    final String words;
    switch (message) {
      case TextMessage(:final text):
        words = text;
        if (canSpeak) add('Read aloud', (_) => speak(message));
        add('Copy', (button) => unawaited(_copy(text, button)));
      case VoiceMessage(:final duration):
        words = 'A voice recording of ${(duration.inMilliseconds / 1000).toStringAsFixed(1)} seconds.';
        if (canUseVoice) {
          add('Play', (_) => unawaited(playVoice(message)));
        } else {
          row.append(element('span', text: 'This browser cannot play it. Use a current version of Chrome or Safari.'));
        }
    }
    return element('div', className: 'result')
      ..append(element('p', className: 'words', text: words)..dir = 'auto')
      ..append(row);
  }

  Future<void> _copy(String text, web.HTMLButtonElement button) async {
    try {
      await web.window.navigator.clipboard.writeText(text).toDart;
      button.textContent = 'Copied';
    } catch (_) {
      button.textContent = 'Not permitted';
    }
  }
}
