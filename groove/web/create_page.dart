import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:groove/groove.dart';
import 'package:web/web.dart' as web;

import 'dom.dart';
import 'save_file.dart';
import 'voice.dart';

/// The page that makes a disc and prints it.
final class CreatePage {
  final _text = byId<web.HTMLTextAreaElement>('text');
  final _language = byId<web.HTMLSelectElement>('language');
  final _size = byId<web.HTMLSelectElement>('size');
  final _width = byId<web.HTMLSelectElement>('width');
  final _record = byId<web.HTMLButtonElement>('record');
  final _status = byId<web.HTMLElement>('create-status');
  final _recorder = VoiceRecorder();

  VoiceMessage? _voice;
  bool _isVoice = false;
  GrooveDisc? _disc;
  Timer? _wait;
  Timer? _clock;

  static const _longest = 14;

  /// Shows the first disc and connects the controls.
  void init() {
    _size.append(_option('', 'Automatic: the widest line that fits'));
    for (final size in GrooveSize.values) {
      _size.append(_option(size.name, '${size.label}: up to ${_count(size.capacity)} bytes'));
    }
    _restore();
    on(_text, 'input', (_) => _later());
    for (final control in [_language, _size]) {
      on(control, 'change', (_) => _update());
    }
    on(byId('kind-text'), 'click', (_) => _choose(isVoice: false));
    on(byId('kind-voice'), 'click', (_) => _choose(isVoice: true));
    on(_record, 'click', (_) => unawaited(_toggleRecord()));
    on(byId('voice-play'), 'click', (_) => unawaited(playVoice(_voice!)));
    on(byId('save'), 'click', (_) => unawaited(_save('groove-code.pdf', _sheet)));
    on(byId('test-sheet'), 'click', (_) => unawaited(_save('groove-test-sheet.pdf', _testSheet)));
    on(byId('print'), 'click', (_) => _print());
    if (!isInFrame) byId<web.HTMLElement>('print').hidden = false.toJS;
    if (!canUseVoice) {
      _record.disabled = true;
      byId<web.HTMLElement>('voice-note').textContent = 'This browser cannot make the sound. Use Chrome or Edge.';
    }
    _update();
  }

  web.HTMLElement _option(String value, String text) => element('option', text: text)..setAttribute('value', value);

  String _count(int number) => number < 1000 ? '$number' : '${number ~/ 1000},${'${number % 1000}'.padLeft(3, '0')}';

  void _choose({required bool isVoice}) {
    _isVoice = isVoice;
    byId<web.HTMLElement>('kind-text').setAttribute('aria-pressed', '${!isVoice}');
    byId<web.HTMLElement>('kind-voice').setAttribute('aria-pressed', '$isVoice');
    byId<web.HTMLElement>('panel-text').hidden = isVoice.toJS;
    byId<web.HTMLElement>('panel-voice').hidden = (!isVoice).toJS;
    _update();
  }

  void _later() {
    _wait?.cancel();
    _wait = Timer(const Duration(milliseconds: 300), _update);
  }

  GrooveMessage get _message =>
      _isVoice ? _voice ?? const VoiceMessage([]) : TextMessage(_text.value, language: _language.value);

  void _update() {
    _keep();
    final message = _message;
    final length = message.toBytes().length;
    final chosen = _size.value;
    final size = chosen.isEmpty ? message.bestSize ?? GrooveSize.extraFine : GrooveSize.values.byName(chosen);
    final isEmpty = message is VoiceMessage && message.packets.isEmpty;
    final disc = isEmpty ? null : GrooveDisc.encode(message, size);
    _disc = disc;
    final isTooLong = !isEmpty && disc == null;
    byId<web.HTMLElement>('usage')
      ..textContent = isTooLong
          ? 'Too long: ${_count(length)} of ${_count(size.capacity)} bytes. Shorten it or choose a finer line.'
          : '${size.label} line, ${_count(length)} of ${_count(size.capacity)} bytes used.'
      ..classList.toggle('bad', isTooLong);
    byId<web.HTMLElement>('fill').style.width = '${(100 * length / size.capacity).clamp(0, 100)}%';
    for (final id in ['print', 'save']) {
      byId<web.HTMLButtonElement>(id).disabled = disc == null;
    }
    byId<web.HTMLElement>('disc').innerHTML = disc == null
        ? ''.toJS
        : '<svg viewBox="-101 -101 202 202" role="img" aria-label="The disc">${discShapes(disc, 200)}</svg>'.toJS;
  }

  double get _diameter => double.parse(_width.value);

  GrooveSheet get _sheet => GrooveSheet.single(
    _disc!,
    _diameter,
    'Groove Code, ${_disc!.size.label.toLowerCase()} line, ${_width.value} mm wide',
  );

  GrooveSheet get _testSheet {
    PlacedDisc place(GrooveSize size) {
      final text = 'This is the test disc with the ${size.label.toLowerCase()} line. It works.';
      return (
        disc: GrooveDisc.encode(TextMessage(text, language: 'en'), size)!,
        x: size.index.isEven ? 56 : 154,
        y: size.index < 2 ? 62 : 172,
        diameter: 90,
        caption: '${size.label}: up to ${_count(size.capacity)} bytes',
      );
    }

    return GrooveSheet([for (final size in GrooveSize.values) place(size)]);
  }

  Future<void> _save(String name, GrooveSheet sheet) async {
    try {
      final isSaved = await saveFile(name, sheet.toPdf());
      _say(isSaved ? 'Saved. Print it at 100%, not “fit to page”.' : 'This view cannot save files.', isBad: !isSaved);
    } catch (error) {
      web.console.error('$error'.toJS);
      _say('The file was not saved.', isBad: true);
    }
  }

  void _print() {
    byId<web.HTMLElement>('sheet').innerHTML = _sheet.toSvg().toJS;
    web.window.print();
  }

  void _say(String text, {bool isBad = false}) => _status
    ..textContent = text
    ..classList.toggle('bad', isBad);

  Future<void> _toggleRecord() async {
    if (_recorder.isOn) return _finishRecord();
    _record.disabled = true;
    try {
      await _recorder.start();
    } catch (error) {
      web.console.error('$error'.toJS);
      return _say('The microphone is not available here. Permit it in the browser, or use text.', isBad: true);
    } finally {
      _record.disabled = false;
    }
    var seconds = 0;
    _record.textContent = 'Stop (0 s)';
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      _record.textContent = 'Stop (${++seconds} s)';
      if (seconds >= _longest) unawaited(_finishRecord());
    });
  }

  Future<void> _finishRecord() async {
    _clock?.cancel();
    _record
      ..textContent = 'Working…'
      ..disabled = true;
    try {
      final voice = _voice = await _recorder.stop();
      byId<web.HTMLElement>('voice-play').hidden = false.toJS;
      byId<web.HTMLElement>('voice-note').textContent =
          '${(voice.duration.inMilliseconds / 1000).toStringAsFixed(1)} seconds are on the disc.';
      _update();
    } catch (error) {
      web.console.error('$error'.toJS);
      _say('The recording did not work.', isBad: true);
    } finally {
      _record
        ..textContent = 'Record again'
        ..disabled = false;
    }
  }

  /// Keeps the text in this browser. Some browsers do not permit that, and the page then works without it.
  void _keep() {
    try {
      web.window.localStorage
        ..setItem('groove-text', _text.value)
        ..setItem('groove-language', _language.value);
    } catch (_) {
      return;
    }
  }

  void _restore() {
    try {
      final text = web.window.localStorage.getItem('groove-text');
      if (text != null && text.isNotEmpty) _text.value = text;
      final language = web.window.localStorage.getItem('groove-language');
      if (language != null) _language.value = language;
    } catch (_) {
      return;
    }
  }
}

/// Whether the page can ask for a camera or a microphone.
bool get hasDevices => (web.window.navigator as JSObject)['mediaDevices'].isA<JSObject>();
