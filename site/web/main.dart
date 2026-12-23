import 'dart:async';
import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_qr/pure_qr.dart';
import 'package:pure_qr_site/src/content.dart';
import 'package:pure_qr_site/src/design.dart';
import 'package:web/web.dart' as web;

/// The design on the page. Each change replaces it.
Design _design = const Design();

final _kindChips = <ContentKind, web.Element>{};
final _presetTiles = <String, web.Element>{};
final _moduleTiles = <QrModuleShape, web.Element>{};
final _finderTiles = <QrFinderShape, web.Element>{};
final _eccChips = <ErrorCorrection, web.Element>{};

Timer? _previewTimer;
Timer? _checkTimer;
Timer? _presetTimer;

void main() {
  _buildKinds();
  _buildFields();
  _buildPresets();
  _buildShapes();
  _buildOptions();
  _wireControls();
  _sync();
  _renderPreview();
  _renderPresets();
  _scheduleCheck();
}

T _byId<T extends JSObject>(String id) => web.document.getElementById(id)! as T;

void _on(web.EventTarget target, String type, void Function(web.Event event) handler) =>
    target.addEventListener(type, handler.toJS);

web.HTMLElement _element(String tag, {String? className, String? text}) {
  final element = web.document.createElement(tag) as web.HTMLElement;
  if (className != null) element.className = className;
  if (text != null) element.textContent = text;
  return element;
}

/// Changes the design, updates the controls and draws the code again.
///
/// If [content] is `true`, the change also draws the previews of the presets again, because they show the content.
void _update(Design design, {bool content = false}) {
  _design = design;
  _sync();
  _previewTimer?.cancel();
  _previewTimer = Timer(const Duration(milliseconds: 80), _renderPreview);
  _scheduleCheck();
  if (content) {
    _presetTimer?.cancel();
    _presetTimer = Timer(const Duration(milliseconds: 350), _renderPresets);
  }
}

// The controls.

web.HTMLElement _radio(String label, void Function() select, {String className = 'chip'}) {
  final button = _element('button', className: className, text: label) as web.HTMLButtonElement
    ..type = 'button'
    ..setAttribute('role', 'radio');
  _on(button, 'click', (_) => select());
  return button;
}

web.HTMLElement _tile(String label, String? image, void Function() select) {
  final button = _element('button', className: 'tile') as web.HTMLButtonElement
    ..type = 'button'
    ..setAttribute('role', 'radio')
    ..setAttribute('aria-label', label)
    ..append(
      _element('img') as web.HTMLImageElement
        ..alt = ''
        ..src = image ?? '',
    )
    ..append(_element('span', text: label));
  _on(button, 'click', (_) => select());
  return button;
}

String _svgUri(String svg) => 'data:image/svg+xml;charset=utf-8,${Uri.encodeComponent(svg)}';

void _buildKinds() {
  final box = _byId<web.HTMLElement>('kinds');
  for (final kind in ContentKind.values) {
    final chip = _radio(kind.label, () {
      if (kind == _design.kind) return;
      _update(_design.copyWith(kind: kind), content: true);
      _buildFields();
    });
    _kindChips[kind] = chip;
    box.append(chip);
  }
}

void _buildFields() {
  final box = _byId<web.HTMLElement>('fields')..textContent = '';
  for (final field in _design.kind.fields) {
    box.append(_fieldOf(field));
  }
}

web.HTMLElement _fieldOf(FieldSpec field) {
  final value = _design.fields[field.id] ?? '';
  void change(String text) => _update(_design.copyWith(fields: {..._design.fields, field.id: text}), content: true);
  if (field.type == FieldType.toggle) {
    final box = _element('input') as web.HTMLInputElement
      ..type = 'checkbox'
      ..id = 'f-${field.id}'
      ..checked = value == 'true';
    _on(box, 'change', (_) => change(box.checked ? 'true' : ''));
    return _element('label', className: 'check')
      ..append(box)
      ..append(web.document.createTextNode(field.label));
  }
  final label = _element('label', className: 'field', text: field.label);
  final web.HTMLElement input;
  if (field.type == FieldType.security) {
    final select = _element('select') as web.HTMLSelectElement;
    for (final (security, name) in [
      (QrWifiSecurity.wpa, 'WPA or WPA2'),
      (QrWifiSecurity.wpa3, 'WPA3'),
      (QrWifiSecurity.wep, 'WEP'),
      (QrWifiSecurity.none, 'None'),
    ]) {
      select.append(_element('option', text: name) as web.HTMLOptionElement..value = security.name);
    }
    select.value = value;
    _on(select, 'change', (_) => change(select.value));
    input = select;
  } else if (field.type == FieldType.multiline) {
    final area = _element('textarea') as web.HTMLTextAreaElement
      ..value = value
      ..rows = 3;
    _on(area, 'input', (_) => change(area.value));
    input = area;
    label.classList.add('wide');
  } else {
    final box = _element('input') as web.HTMLInputElement
      ..type = _inputType(field.type)
      ..value = value;
    if (field.type == FieldType.number) box.step = 'any';
    if (field.type == FieldType.url) label.classList.add('wide');
    _on(box, 'input', (_) => change(box.value));
    input = box;
  }
  input.id = 'f-${field.id}';
  return label..append(input);
}

String _inputType(FieldType type) => switch (type) {
  FieldType.url => 'url',
  FieldType.number => 'number',
  FieldType.phone => 'tel',
  FieldType.email => 'email',
  FieldType.dateTime => 'datetime-local',
  FieldType.text || FieldType.multiline || FieldType.security || FieldType.toggle => 'text',
};

void _buildPresets() {
  final box = _byId<web.HTMLElement>('presets');
  for (final MapEntry(key: group, value: styles) in styleGroups.entries) {
    final grid = _element('div', className: 'presets');
    for (final name in styles.keys) {
      final tile = _tile(styleLabel(group, name), null, () => _update(_design.withPreset(name)))
        ..setAttribute('aria-label', '$group, ${styleLabel(group, name)}');
      _presetTiles[name] = tile;
      grid.append(tile);
    }
    box
      ..append(_element('h3', text: group))
      ..append(grid);
  }
}

/// The second color and the details of the samples of the shapes.
const _sampleAccent = QrFill.solid(0xFF6B7280);
const _sampleDetail = QrFill.solid(0xFFFFFFFF);

void _buildShapes() {
  final symbol = encodeQR(text: 'pure_qr', opts: const QrOpts(version: 1)).valueOrNull;
  if (symbol == null) return;
  // The view box is in modules. A crop shows a few modules large enough to see their shape.
  String? sample(QrStyle style, String viewBox) => switch (QrSvg.render(symbol, style: style, size: 96)) {
    QrSuccess(:final value) => _svgUri(value.replaceFirst(RegExp('viewBox="[^"]*"'), 'viewBox="$viewBox"')),
    QrFailure() => null,
  };
  final modules = _byId<web.HTMLElement>('module-shapes');
  for (final shape in QrModuleShape.values) {
    final image = sample(
      QrStyle(
        modules: QrModuleStyle(shape: shape, accentFill: _sampleAccent, detailFill: _sampleDetail),
        quietZone: 1,
      ),
      '10 10 8 8',
    );
    final tile = _tile(_nameOf(shape.name), image, () => _update(_design.copyWith(shape: shape)));
    _moduleTiles[shape] = tile;
    modules.append(tile);
  }
  final finders = _byId<web.HTMLElement>('finder-shapes');
  for (final shape in QrFinderShape.values) {
    final image = sample(
      QrStyle(
        modules: const QrModuleStyle(fill: QrFill.solid(0xFFB8C0CA)),
        finders: QrFinderStyle(
          ring: shape,
          center: shape,
          ringFill: const QrFill.solid(0xFF000000),
          ringAccentFill: _sampleAccent,
          centerAccentFill: _sampleAccent,
        ),
        quietZone: 1,
      ),
      '0 0 9.5 9.5',
    );
    final tile = _tile(_nameOf(shape.name), image, () => _update(_design.copyWith(ring: shape, center: shape)));
    _finderTiles[shape] = tile;
    finders.append(tile);
  }
}

/// Returns a name such as `crossStitch` as "cross stitch".
String _nameOf(String name) => name.replaceAllMapped(RegExp('[A-Z]'), (m) => ' ${m[0]!.toLowerCase()}');

void _buildOptions() {
  final mode = _byId<web.HTMLSelectElement>('fill-mode');
  for (final fill in FillMode.values) {
    mode.append(_element('option', text: fill.label) as web.HTMLOptionElement..value = fill.name);
  }
  final ecc = _byId<web.HTMLElement>('ecc');
  for (final (level, label) in [
    (ErrorCorrection.low, 'L · 7%'),
    (ErrorCorrection.medium, 'M · 15%'),
    (ErrorCorrection.quartile, 'Q · 25%'),
    (ErrorCorrection.high, 'H · 30%'),
  ]) {
    final chip = _radio(label, () => _update(_design.copyWith(ecc: level)));
    _eccChips[level] = chip;
    ecc.append(chip);
  }
}

void _wireControls() {
  final size = _byId<web.HTMLInputElement>('module-size');
  _on(size, 'input', (_) => _update(_design.copyWith(size: double.tryParse(size.value))));
  final mode = _byId<web.HTMLSelectElement>('fill-mode');
  _on(mode, 'change', (_) {
    final colors = _design.moduleColors;
    _update(_design.copyWith(fill: (mode: FillMode.values.byName(mode.value), first: colors.first, last: colors.last)));
  });
  for (final (id, apply) in <(String, Design Function(QrColor))>[
    (
      'color-first',
      (c) => _design.copyWith(fill: (mode: _design.moduleColors.mode, first: c, last: _design.moduleColors.last)),
    ),
    (
      'color-last',
      (c) => _design.copyWith(fill: (mode: _design.moduleColors.mode, first: _design.moduleColors.first, last: c)),
    ),
    ('color-finder', (c) => _design.copyWith(finderColor: c)),
    ('color-background', (c) => _design.copyWith(background: c, transparent: false)),
  ]) {
    final input = _byId<web.HTMLInputElement>(id);
    _on(input, 'input', (_) {
      if (colorOf(input.value) case final color?) _update(apply(color));
    });
  }
  final transparent = _byId<web.HTMLInputElement>('transparent');
  _on(transparent, 'change', (_) => _update(_design.copyWith(transparent: transparent.checked)));
  final emblem = _byId<web.HTMLInputElement>('emblem');
  _on(emblem, 'change', (_) => _update(_design.copyWith(emblem: emblem.checked)));
  _on(_byId('reset-style'), 'click', (_) => _update(_design.withPreset(_design.preset)));
  _wireImages();
  _wireOutputs();
}

void _wireImages() {
  final logo = _byId<web.HTMLInputElement>('logo-file');
  _on(logo, 'change', (_) async {
    final image = await _imageOf(logo.files?.item(0), 256);
    logo.value = '';
    if (image != null) _update(_design.copyWith(logo: image));
  });
  _on(_byId('logo-remove'), 'click', (_) => _update(_design.withoutLogo()));
  final logoSize = _byId<web.HTMLInputElement>('logo-size');
  _on(logoSize, 'input', (_) => _update(_design.copyWith(logoSize: double.tryParse(logoSize.value))));
  final picture = _byId<web.HTMLInputElement>('picture-file');
  _on(picture, 'change', (_) async {
    final image = await _imageOf(picture.files?.item(0), 512);
    picture.value = '';
    if (image != null) _update(_design.copyWith(picture: image));
  });
  _on(_byId('picture-remove'), 'click', (_) => _update(_design.withoutPicture()));
}

void _wireOutputs() {
  _on(_byId('download-svg'), 'click', (_) {
    if (render(_design, size: 1024).svg case final svg?) _download('${_fileName()}.svg', svg.toJS, 'image/svg+xml');
  });
  _on(_byId('download-png'), 'click', (_) {
    final size = int.tryParse(_byId<web.HTMLSelectElement>('png-size').value) ?? 1024;
    if (renderPng(_design, size) case final png?) _download('${_fileName()}.png', png.toJS, 'image/png');
  });
  _on(_byId('copy-text'), 'click', (_) async {
    final text = _design.content().valueOrNull;
    if (text == null) return;
    await web.window.navigator.clipboard.writeText(text).toDart;
    _byId<web.HTMLElement>('copy-text').textContent = 'Copied';
    Timer(const Duration(seconds: 2), () => _byId<web.HTMLElement>('copy-text').textContent = 'Copy the text');
  });
}

String _fileName() => 'qr-${_design.kind.name}-${_design.preset}';

void _download(String name, JSAny part, String type) {
  final blob = web.Blob(<JSAny>[part].toJS, web.BlobPropertyBag(type: type));
  final url = web.URL.createObjectURL(blob);
  final anchor = _element('a') as web.HTMLAnchorElement
    ..href = url
    ..download = name;
  web.document.body!.append(anchor);
  anchor.click();
  anchor.remove();
  Timer(const Duration(seconds: 5), () => web.URL.revokeObjectURL(url));
}

/// Reads the pixels of an image [file], with a maximum side of [maxSide] pixels. Returns `null` if it cannot.
Future<QrImage?> _imageOf(web.File? file, int maxSide) async {
  if (file == null) return null;
  final url = web.URL.createObjectURL(file);
  final image = web.HTMLImageElement();
  final loaded = Completer<bool>();
  _on(image, 'load', (_) => loaded.complete(true));
  _on(image, 'error', (_) => loaded.complete(false));
  image.src = url;
  final ok = await loaded.future;
  web.URL.revokeObjectURL(url);
  if (!ok || image.naturalWidth == 0 || image.naturalHeight == 0) return null;
  final scale = math.min(1, maxSide / math.max(image.naturalWidth, image.naturalHeight));
  final width = math.max(1, (image.naturalWidth * scale).round());
  final height = math.max(1, (image.naturalHeight * scale).round());
  final canvas = web.HTMLCanvasElement()
    ..width = width
    ..height = height;
  final context = canvas.getContext('2d')! as web.CanvasRenderingContext2D..drawImage(image, 0, 0, width, height);
  final pixels = context.getImageData(0, 0, width, height).data.toDart;
  return QrImage(
    width: width,
    height: height,
    data: Uint8List.view(pixels.buffer, pixels.offsetInBytes, pixels.length),
    format: ImageFormat.rgba,
  );
}

// The state of the controls.

void _check(Map<Object, web.Element> group, Object selected) {
  for (final MapEntry(:key, :value) in group.entries) {
    value.setAttribute('aria-checked', '${key == selected}');
  }
}

void _sync() {
  final design = _design;
  _check(_kindChips, design.kind);
  _check(_presetTiles, design.preset);
  _check(_moduleTiles, design.moduleShape);
  _check(_finderTiles, design.finderRing == design.finderCenter ? design.finderRing : '');
  _check(_eccChips, design.ecc);
  _byId<web.HTMLInputElement>('module-size').value = '${design.moduleSize}';
  _byId<web.HTMLElement>('size-value').textContent = design.moduleSize.toStringAsFixed(2);
  final colors = design.moduleColors;
  _byId<web.HTMLSelectElement>('fill-mode').value = colors.mode.name;
  _byId<web.HTMLInputElement>('color-first').value = cssOf(colors.first);
  _byId<web.HTMLInputElement>('color-last').value = cssOf(colors.last);
  _byId<web.HTMLElement>('last-color').toggleAttribute('hidden', colors.mode == FillMode.solid);
  _byId<web.HTMLInputElement>('color-finder').value = cssOf(design.finderColorOrBase);
  _byId<web.HTMLInputElement>('color-background').value = cssOf(design.backgroundColor);
  _byId<web.HTMLInputElement>('transparent').checked = design.transparent;
  _byId<web.HTMLElement>('emblem-field').toggleAttribute('hidden', design.logo != null || design.base.logo == null);
  _byId<web.HTMLInputElement>('emblem').checked = design.emblem;
  _byId<web.HTMLElement>('logo-remove').toggleAttribute('hidden', design.logo == null);
  _byId<web.HTMLElement>('logo-size-field').toggleAttribute('hidden', design.logo == null);
  _byId<web.HTMLInputElement>('logo-size').value = '${design.logoSize}';
  _byId<web.HTMLElement>('logo-size-value').textContent = '${(design.logoSize * 100).round()}%';
  _byId<web.HTMLElement>('picture-remove').toggleAttribute('hidden', design.picture == null);
}

// The drawings.

void _renderPreview() {
  final rendered = render(_design);
  final code = _byId<web.HTMLElement>('code');
  if (rendered.svg case final svg?) {
    code.innerHTML = svg.toJS;
  } else {
    code
      ..textContent = ''
      ..append(_element('p', className: 'problem', text: rendered.problem ?? 'The code cannot be made.'));
  }
  _byId<web.HTMLElement>('stage').classList.toggle('transparent', _design.transparent);
  _byId<web.HTMLElement>('facts').textContent = rendered.facts ?? '';
  _byId<web.HTMLElement>('text').textContent = rendered.text ?? '';
  final raised = rendered.ecc != null && rendered.ecc != _design.ecc;
  _byId<web.HTMLElement>('ecc-hint').textContent = raised
      ? 'The logo needs more correction, so the code uses level ${rendered.ecc!.name[0].toUpperCase()}.'
      : 'More correction makes a larger code that survives more damage. A logo raises it when it needs to.';
  for (final id in ['download-svg', 'download-png']) {
    _byId<web.HTMLButtonElement>(id).disabled = rendered.svg == null;
  }
}

void _renderPresets() {
  for (final MapEntry(key: name, value: svg) in presetPreviews(_design).entries) {
    _presetTiles[name]?.querySelector('img')?.setAttribute('src', _svgUri(svg));
  }
}

void _scheduleCheck() {
  _setStatus('busy', 'Checking that the code scans…');
  _checkTimer?.cancel();
  _checkTimer = Timer(const Duration(milliseconds: 600), () {
    if (_design.symbol() case QrFailure()) return _setStatus('warn', 'Fill in the fields to make a code.');
    final warnings = checkDesign(_design);
    if (warnings.isEmpty) {
      return _setStatus('ok', 'Scans well: the decoder reads it small, large and a little blurred.');
    }
    _setStatus('warn', warnings.join(' '));
  });
}

void _setStatus(String kind, String text) {
  _byId<web.HTMLElement>('status')
    ..className = 'status $kind'
    ..textContent = text;
}
