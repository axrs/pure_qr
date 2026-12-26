import 'dart:async';
import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_qr/pure_qr.dart';
import 'package:pure_qr_site/src/content.dart';
import 'package:pure_qr_site/src/design.dart';
import 'package:web/web.dart' as web;

import 'dom.dart';
import 'scanner.dart';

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
  Scanner().init();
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
  final button = element('button', className: className, text: label) as web.HTMLButtonElement
    ..type = 'button'
    ..setAttribute('role', 'radio');
  on(button, 'click', (_) => select());
  return button;
}

web.HTMLElement _tile(String label, String? image, void Function() select) {
  final button = element('button', className: 'tile') as web.HTMLButtonElement
    ..type = 'button'
    ..setAttribute('role', 'radio')
    ..setAttribute('aria-label', label)
    ..append(
      element('img') as web.HTMLImageElement
        ..alt = ''
        ..src = image ?? '',
    )
    ..append(element('span', text: label));
  on(button, 'click', (_) => select());
  return button;
}

String _svgUri(String svg) => 'data:image/svg+xml;charset=utf-8,${Uri.encodeComponent(svg)}';

void _buildKinds() {
  final box = byId<web.HTMLElement>('kinds');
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
  final box = byId<web.HTMLElement>('fields')..textContent = '';
  for (final field in _design.kind.fields) {
    box.append(_fieldOf(field));
  }
}

web.HTMLElement _fieldOf(FieldSpec field) {
  final value = _design.fields[field.id] ?? '';
  void change(String text) => _update(_design.copyWith(fields: {..._design.fields, field.id: text}), content: true);
  if (field.type == FieldType.toggle) {
    final box = element('input') as web.HTMLInputElement
      ..type = 'checkbox'
      ..id = 'f-${field.id}'
      ..checked = value == 'true';
    on(box, 'change', (_) => change(box.checked ? 'true' : ''));
    return element('label', className: 'check')
      ..append(box)
      ..append(web.document.createTextNode(field.label));
  }
  final label = element('label', className: 'field', text: field.label);
  final web.HTMLElement input;
  if (field.type == FieldType.security) {
    final select = element('select') as web.HTMLSelectElement;
    for (final (security, name) in [
      (QrWifiSecurity.wpa, 'WPA or WPA2'),
      (QrWifiSecurity.wpa3, 'WPA3'),
      (QrWifiSecurity.wep, 'WEP'),
      (QrWifiSecurity.none, 'None'),
    ]) {
      select.append(element('option', text: name) as web.HTMLOptionElement..value = security.name);
    }
    select.value = value;
    on(select, 'change', (_) => change(select.value));
    input = select;
  } else if (field.type == FieldType.multiline) {
    final area = element('textarea') as web.HTMLTextAreaElement
      ..value = value
      ..rows = 3;
    on(area, 'input', (_) => change(area.value));
    input = area;
    label.classList.add('wide');
  } else {
    final box = element('input') as web.HTMLInputElement
      ..type = _inputType(field.type)
      ..value = value;
    if (field.type == FieldType.number) box.step = 'any';
    if (field.type == FieldType.url) label.classList.add('wide');
    on(box, 'input', (_) => change(box.value));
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
  final box = byId<web.HTMLElement>('presets');
  for (final MapEntry(key: group, value: styles) in styleGroups.entries) {
    final grid = element('div', className: 'presets');
    for (final name in styles.keys) {
      final tile = _tile(styleLabel(group, name), null, () => _update(_design.withPreset(name)))
        ..setAttribute('aria-label', '$group, ${styleLabel(group, name)}');
      _presetTiles[name] = tile;
      grid.append(tile);
    }
    box
      ..append(element('h3', text: group))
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
  final modules = byId<web.HTMLElement>('module-shapes');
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
  final finders = byId<web.HTMLElement>('finder-shapes');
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
  final mode = byId<web.HTMLSelectElement>('fill-mode');
  for (final fill in FillMode.values) {
    mode.append(element('option', text: fill.label) as web.HTMLOptionElement..value = fill.name);
  }
  final ecc = byId<web.HTMLElement>('ecc');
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
  final size = byId<web.HTMLInputElement>('module-size');
  on(size, 'input', (_) => _update(_design.copyWith(size: double.tryParse(size.value))));
  final mode = byId<web.HTMLSelectElement>('fill-mode');
  on(mode, 'change', (_) {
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
    final input = byId<web.HTMLInputElement>(id);
    on(input, 'input', (_) {
      if (colorOf(input.value) case final color?) _update(apply(color));
    });
  }
  final transparent = byId<web.HTMLInputElement>('transparent');
  on(transparent, 'change', (_) => _update(_design.copyWith(transparent: transparent.checked)));
  final emblem = byId<web.HTMLInputElement>('emblem');
  on(emblem, 'change', (_) => _update(_design.copyWith(emblem: emblem.checked)));
  on(byId('reset-style'), 'click', (_) => _update(_design.withPreset(_design.preset)));
  _wireImages();
  _wireOutputs();
}

void _wireImages() {
  final logo = byId<web.HTMLInputElement>('logo-file');
  on(logo, 'change', (_) async {
    final image = await _imageOf(logo.files?.item(0), 256);
    logo.value = '';
    if (image != null) _update(_design.copyWith(logo: image));
  });
  on(byId('logo-remove'), 'click', (_) => _update(_design.withoutLogo()));
  final logoSize = byId<web.HTMLInputElement>('logo-size');
  on(logoSize, 'input', (_) => _update(_design.copyWith(logoSize: double.tryParse(logoSize.value))));
  final picture = byId<web.HTMLInputElement>('picture-file');
  on(picture, 'change', (_) async {
    final image = await _imageOf(picture.files?.item(0), 512);
    picture.value = '';
    if (image != null) _update(_design.copyWith(picture: image));
  });
  on(byId('picture-remove'), 'click', (_) => _update(_design.withoutPicture()));
}

void _wireOutputs() {
  on(byId('download-svg'), 'click', (_) {
    if (render(_design, size: 1024).svg case final svg?) _download('${_fileName()}.svg', svg.toJS, 'image/svg+xml');
  });
  on(byId('download-png'), 'click', (_) {
    final size = int.tryParse(byId<web.HTMLSelectElement>('png-size').value) ?? 1024;
    if (renderPng(_design, size) case final png?) _download('${_fileName()}.png', png.toJS, 'image/png');
  });
  on(byId('copy-text'), 'click', (_) async {
    final text = _design.content().valueOrNull;
    if (text == null) return;
    await web.window.navigator.clipboard.writeText(text).toDart;
    byId<web.HTMLElement>('copy-text').textContent = 'Copied';
    Timer(const Duration(seconds: 2), () => byId<web.HTMLElement>('copy-text').textContent = 'Copy the text');
  });
}

String _fileName() => 'qr-${_design.kind.name}-${_design.preset}';

void _download(String name, JSAny part, String type) {
  final blob = web.Blob(<JSAny>[part].toJS, web.BlobPropertyBag(type: type));
  final url = web.URL.createObjectURL(blob);
  final anchor = element('a') as web.HTMLAnchorElement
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
  on(image, 'load', (_) => loaded.complete(true));
  on(image, 'error', (_) => loaded.complete(false));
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
  byId<web.HTMLInputElement>('module-size').value = '${design.moduleSize}';
  byId<web.HTMLElement>('size-value').textContent = design.moduleSize.toStringAsFixed(2);
  final colors = design.moduleColors;
  byId<web.HTMLSelectElement>('fill-mode').value = colors.mode.name;
  byId<web.HTMLInputElement>('color-first').value = cssOf(colors.first);
  byId<web.HTMLInputElement>('color-last').value = cssOf(colors.last);
  byId<web.HTMLElement>('last-color').toggleAttribute('hidden', colors.mode == FillMode.solid);
  byId<web.HTMLInputElement>('color-finder').value = cssOf(design.finderColorOrBase);
  byId<web.HTMLInputElement>('color-background').value = cssOf(design.backgroundColor);
  byId<web.HTMLInputElement>('transparent').checked = design.transparent;
  byId<web.HTMLElement>('emblem-field').toggleAttribute('hidden', design.logo != null || design.base.logo == null);
  byId<web.HTMLInputElement>('emblem').checked = design.emblem;
  byId<web.HTMLElement>('logo-remove').toggleAttribute('hidden', design.logo == null);
  byId<web.HTMLElement>('logo-size-field').toggleAttribute('hidden', design.logo == null);
  byId<web.HTMLInputElement>('logo-size').value = '${design.logoSize}';
  byId<web.HTMLElement>('logo-size-value').textContent = '${(design.logoSize * 100).round()}%';
  byId<web.HTMLElement>('picture-remove').toggleAttribute('hidden', design.picture == null);
}

// The drawings.

void _renderPreview() {
  final rendered = render(_design);
  final code = byId<web.HTMLElement>('code');
  if (rendered.svg case final svg?) {
    code.innerHTML = svg.toJS;
  } else {
    code
      ..textContent = ''
      ..append(element('p', className: 'problem', text: rendered.problem ?? 'The code cannot be made.'));
  }
  byId<web.HTMLElement>('stage').classList.toggle('transparent', _design.transparent);
  byId<web.HTMLElement>('facts').textContent = rendered.facts ?? '';
  byId<web.HTMLElement>('text').textContent = rendered.text ?? '';
  final raised = rendered.ecc != null && rendered.ecc != _design.ecc;
  byId<web.HTMLElement>('ecc-hint').textContent = raised
      ? 'The logo needs more correction, so the code uses level ${rendered.ecc!.name[0].toUpperCase()}.'
      : 'More correction makes a larger code that survives more damage. A logo raises it when it needs to.';
  for (final id in ['download-svg', 'download-png']) {
    byId<web.HTMLButtonElement>(id).disabled = rendered.svg == null;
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
  byId<web.HTMLElement>('status')
    ..className = 'status $kind'
    ..textContent = text;
}
