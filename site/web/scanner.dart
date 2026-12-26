import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:pure_qr_site/src/scan.dart';
import 'package:web/web.dart' as web;

import 'dom.dart';
import 'frame_message.dart';

/// The section of the page that reads codes with the camera.
final class Scanner {
  final _video = byId<web.HTMLVideoElement>('scan-video');
  final _overlay = byId<web.HTMLCanvasElement>('scan-overlay');
  final _toggle = byId<web.HTMLButtonElement>('scan-toggle');
  final _list = byId<web.HTMLElement>('scan-list');
  final _frame = web.HTMLCanvasElement();
  final _groups = {...ScanGroup.defaults};
  final _log = ScanLog();
  final _rows = <String, web.HTMLElement>{};

  web.Worker? _worker;
  web.MediaStream? _stream;

  /// Each start and each stop changes this number. A late answer of the browser then does not start the camera again.
  int _session = 0;
  double _sentAt = 0;
  double _averageMs = 0;

  /// Shows the controls, or a message if the browser cannot use a camera.
  void init() {
    if (!_isSupported) {
      _toggle.hidden = true.toJS;
      byId<web.HTMLElement>('scan-groups').hidden = true.toJS;
      _setStatus(
        'warn',
        web.window.isSecureContext
            ? 'This browser cannot use a camera. Open this page in a current version of Chrome, Edge, Firefox or Safari.'
            : 'The camera needs a secure address. Open this page with https.',
      );
      return;
    }
    _buildGroups();
    on(_toggle, 'click', (_) => _stream == null ? unawaited(_start()) : _stop());
    on(byId('scan-clear'), 'click', (_) => _clear());
    on(web.window, 'pagehide', (_) => _stop());
    _setStatus('', 'The camera is off.');
  }

  bool get _isSupported {
    final devices = (web.window.navigator as JSObject)['mediaDevices'];
    return devices.isA<JSObject>() && (devices! as JSObject).has('getUserMedia') && globalContext.has('Worker');
  }

  void _buildGroups() {
    final box = byId<web.HTMLElement>('scan-groups');
    for (final group in ScanGroup.values) {
      final chip = element('button', className: 'chip', text: group.label) as web.HTMLButtonElement
        ..type = 'button'
        ..setAttribute('aria-pressed', '${_groups.contains(group)}');
      on(chip, 'click', (_) {
        if (!_groups.remove(group)) _groups.add(group);
        chip.setAttribute('aria-pressed', '${_groups.contains(group)}');
      });
      box.append(chip);
    }
  }

  Future<void> _start() async {
    final session = ++_session;
    _toggle.disabled = true;
    _setStatus('busy', 'Waiting for the camera…');
    try {
      final stream = await web.window.navigator.mediaDevices.getUserMedia(_constraints).toDart;
      if (session != _session) return _stopTracks(stream);
      _stream = stream;
      _video.srcObject = stream;
      await _video.play().toDart;
      if (session != _session) return;
      _show(stream);
      _nextFrame(session);
    } catch (error) {
      if (session != _session) return;
      web.console.error('The camera did not start: $error'.toJS);
      _stop();
      _setStatus('warn', _messageOf(error));
    } finally {
      _toggle.disabled = false;
    }
  }

  web.MediaStreamConstraints get _constraints => web.MediaStreamConstraints(
    audio: false.toJS,
    video: web.MediaTrackConstraints(
      facingMode: 'environment'.toJS,
      width: web.ConstrainULongRange(ideal: 1280),
      height: web.ConstrainULongRange(ideal: 720),
    ),
  );

  void _show(web.MediaStream stream) {
    final track = stream.getVideoTracks().toDart.first;
    on(track, 'ended', (_) {
      if (_stream != stream) return;
      _stop();
      _setStatus('warn', 'The camera stopped.');
    });
    // A camera that looks at the person is easier to use as a mirror. Many cameras of computers do not give this value.
    final facing = (track.getSettings() as JSObject)['facingMode'];
    final isBack = facing.isA<JSString>() && (facing! as JSString).toDart == 'environment';
    byId<web.HTMLElement>('scan-stage')
      ..classList.toggle('mirror', !isBack)
      ..classList.add('on');
    _toggle.textContent = 'Stop the camera';
    _averageMs = 0;
    _setStatus('busy', 'Hold a code in front of the camera.');
  }

  void _stop() {
    _session++;
    final stream = _stream;
    if (stream != null) _stopTracks(stream);
    _stream = null;
    _video.srcObject = null;
    // This also ends a decode that still runs.
    _worker?.terminate();
    _worker = null;
    _draw(const []);
    byId<web.HTMLElement>('scan-stage').classList.remove('on');
    _toggle.textContent = 'Start the camera';
    byId<web.HTMLElement>('scan-facts').textContent = '';
    _setStatus('', 'The camera is off.');
  }

  void _stopTracks(web.MediaStream stream) {
    for (final track in stream.getTracks().toDart) {
      track.stop();
    }
  }

  web.Worker _createWorker(int session) {
    final worker = web.Worker('worker.dart.js'.toJS);
    on(worker, 'message', (event) {
      if (session == _session) _receive(((event as web.MessageEvent).data! as JSString).toDart, session);
    });
    on(worker, 'error', (_) {
      if (session != _session) return;
      _stop();
      _setStatus('warn', 'The decoder stopped. Start the camera again.');
    });
    return worker;
  }

  /// Sends the next frame to the worker. The browser calls this only while the page is visible.
  void _nextFrame(int session) {
    web.window.requestAnimationFrame(
      (JSNumber _) {
        if (session != _session) return;
        if (_video.videoWidth == 0) return _nextFrame(session);
        final (:width, :height) = frameSizeOf(_video.videoWidth, _video.videoHeight);
        _frame
          ..width = width
          ..height = height;
        final options = {'willReadFrequently': true}.jsify();
        final context = _frame.getContext('2d', options)! as web.CanvasRenderingContext2D
          ..drawImage(_video, 0, 0, width, height);
        final pixels = context.getImageData(0, 0, width, height).data.toDart.buffer.toJS;
        final names = _groups.map((group) => group.name).join(',');
        _sentAt = web.window.performance.now();
        final message = FrameMessage(width: width, height: height, pixels: pixels, groups: names);
        // The worker becomes the owner of the pixels, so the browser does not copy them.
        (_worker ??= _createWorker(session)).postMessage(message, [pixels].toJS);
      }.toJS,
    );
  }

  void _receive(String answer, int session) {
    final hits = decodeHits(answer);
    final ms = web.window.performance.now() - _sentAt;
    _averageMs = _averageMs == 0 ? ms : _averageMs * 0.8 + ms * 0.2;
    _draw(hits);
    _log.add(hits).forEach(_addRow);
    final seen = {for (final hit in hits) hit.key};
    for (final MapEntry(:key, value: row) in _rows.entries) {
      row.classList.toggle('seen', seen.contains(key));
    }
    byId<web.HTMLElement>('scan-facts').textContent =
        '${_frame.width} × ${_frame.height} pixels · ${_averageMs.round()} ms per frame';
    _setStatus(
      hits.isEmpty ? 'busy' : 'ok',
      _groups.isEmpty
          ? 'Switch on a kind of code.'
          : switch (hits.length) {
              0 => 'Hold a code in front of the camera.',
              1 => 'Reading 1 code.',
              final count => 'Reading $count codes.',
            },
    );
    _nextFrame(session);
  }

  /// Draws an outline around each code.
  void _draw(List<ScanHit> hits) {
    _overlay
      ..width = _frame.width
      ..height = _frame.height;
    final context = _overlay.getContext('2d')! as web.CanvasRenderingContext2D
      ..lineWidth = _frame.width / 200
      ..lineJoin = 'round'
      ..strokeStyle = '#22c55e'.toJS
      ..fillStyle = 'rgba(34, 197, 94, 0.2)'.toJS;
    for (final ScanHit(:corners) in hits) {
      context.beginPath();
      for (final (:x, :y) in corners) {
        context.lineTo(x, y);
      }
      context
        ..closePath()
        ..fill()
        ..stroke();
    }
  }

  void _addRow(ScanHit hit) {
    final link = linkOf(hit.text);
    final text = element(link == null ? 'span' : 'a', className: 'scan-text', text: hit.text);
    if (link != null) {
      (text as web.HTMLAnchorElement)
        ..href = link
        ..target = '_blank'
        ..rel = 'noopener noreferrer';
    }
    final copy = element('button', className: 'link', text: 'Copy') as web.HTMLButtonElement
      ..type = 'button'
      ..setAttribute('aria-label', 'Copy ${hit.text}');
    on(copy, 'click', (_) => unawaited(_copy(copy, hit.text)));
    final row = element('li')
      ..append(element('span', className: 'scan-kind', text: hit.kind))
      ..append(text)
      ..append(copy);
    _rows[hit.key] = row;
    _list.prepend(row);
    _syncList();
  }

  Future<void> _copy(web.HTMLElement button, String text) async {
    try {
      await web.window.navigator.clipboard.writeText(text).toDart;
      button.textContent = 'Copied';
    } catch (_) {
      button.textContent = 'Cannot copy';
    }
    Timer(const Duration(seconds: 2), () => button.textContent = 'Copy');
  }

  void _clear() {
    _log.clear();
    _rows.clear();
    _list.textContent = '';
    _syncList();
  }

  void _syncList() {
    final count = _rows.length;
    byId<web.HTMLElement>('scan-count').textContent = count == 0 ? '' : '$count';
    byId<web.HTMLElement>('scan-empty').hidden = (count > 0).toJS;
    byId<web.HTMLElement>('scan-clear').hidden = (count == 0).toJS;
  }

  void _setStatus(String kind, String text) {
    final status = byId<web.HTMLElement>('scan-status')..className = 'status $kind';
    // A screen reader reads each change, so the text changes only when it is different.
    if (status.textContent != text) status.textContent = text;
  }
}

/// Returns the reason why the camera did not start, for the user.
String _messageOf(Object error) {
  // The text of a `DOMException` starts with its name.
  final name = '$error'.split(':').first;
  return switch (name) {
    'NotAllowedError' || 'SecurityError' =>
      'The page has no permission to use the camera. Permit it in the settings of the browser, then start again.',
    'NotFoundError' || 'OverconstrainedError' => 'This device has no camera that the page can use.',
    'NotReadableError' || 'AbortError' => 'The camera is busy. Close the other apps that use it, then start again.',
    _ => 'The camera did not start.',
  };
}
