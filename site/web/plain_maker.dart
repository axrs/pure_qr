import 'dart:async';
import 'dart:js_interop';

import 'package:pure_qr_site/src/plain.dart';
import 'package:web/web.dart' as web;

import 'dom.dart';

/// The part of the page that makes barcodes and the other codes that have no style.
final class PlainMaker {
  PlainKind _kind = PlainKind.ean13;
  PlainCode? _code;
  Timer? _checkTimer;

  /// The text of each kind that the person changed.
  final Map<PlainKind, String> _texts = {};

  final web.HTMLSelectElement _kinds = byId('plain-kind');
  final web.HTMLInputElement _text = byId('plain-text');
  final web.HTMLInputElement _showText = byId('plain-show-text');

  /// Fills the controls, and draws the first code.
  void init() {
    for (final group in PlainGroup.values) {
      final options = element('optgroup')..setAttribute('label', group.label);
      for (final kind in PlainKind.of(group)) {
        options.append(element('option', text: kind.label) as web.HTMLOptionElement..value = kind.name);
      }
      _kinds.append(options);
    }
    on(_kinds, 'change', (_) => _select(PlainKind.values.byName(_kinds.value)));
    on(_text, 'input', (_) {
      _texts[_kind] = _text.value;
      _draw();
    });
    on(_showText, 'change', (_) => _draw());
    on(byId('plain-svg'), 'click', (_) {
      if (_code case final code?) download('${_kind.name}.svg', code.svg.toJS, 'image/svg+xml');
    });
    on(byId('plain-png'), 'click', (_) {
      final width = int.tryParse(byId<web.HTMLSelectElement>('plain-png-size').value) ?? 1024;
      if (_code?.toPng(width) case final png?) download('${_kind.name}.png', png.toJS, 'image/png');
    });
    _select(_kind);
  }

  void _select(PlainKind kind) {
    _kind = kind;
    _kinds.value = kind.name;
    _text.value = _texts[kind] ?? kind.sample;
    byId<web.HTMLElement>('plain-hint').textContent = '${kind.hint}.';
    byId<web.HTMLElement>('plain-show-field').toggleAttribute('hidden', kind.group != PlainGroup.barcode);
    _draw();
  }

  void _draw() {
    final (:code, :problem) = makePlain(_kind, _text.value, showText: _showText.checked);
    _code = code;
    final box = byId<web.HTMLElement>('plain-code');
    if (code != null) {
      box
        ..innerHTML = code.svg.toJS
        ..setAttribute('aria-label', '${_kind.label} with the text ${_text.value}');
    } else {
      box
        ..textContent = ''
        ..append(element('p', className: 'problem', text: problem));
    }
    for (final id in ['plain-svg', 'plain-png']) {
      byId<web.HTMLButtonElement>(id).disabled = code == null;
    }
    _check(code);
  }

  /// Reads the code with the decoder, after the person stops typing.
  void _check(PlainCode? code) {
    _checkTimer?.cancel();
    byId<web.HTMLElement>('plain-status').toggleAttribute('hidden', code == null);
    if (code == null) return;
    _setStatus('busy', 'Checking that the code scans…');
    _checkTimer = Timer(const Duration(milliseconds: 400), () {
      if (code.isReadable) {
        _setStatus('ok', 'The decoder of this page reads it.');
      } else {
        _setStatus('warn', 'The decoder of this page does not read it. Try a shorter text.');
      }
    });
  }

  void _setStatus(String kind, String text) {
    byId<web.HTMLElement>('plain-status')
      ..className = 'status $kind'
      ..textContent = text;
  }
}
