import 'dart:async';
import 'dart:isolate';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_qr/pure_qr.dart';

import 'design.dart';
import 'samples.dart';

/// A page that makes a styled code from each kind of content, with a preset and the changes of the user.
class CreatePage extends StatefulWidget {
  /// Creates the page.
  const CreatePage({super.key});

  @override
  State<CreatePage> createState() => _CreatePageState();
}

class _CreatePageState extends State<CreatePage> {
  CodeDesign _design = const CodeDesign();
  DesignPreview? _preview;
  Map<String, Uint8List> _thumbnails = const {};
  ShapeSamples? _shapes;
  int _request = 0;
  int _thumbnailRequest = 0;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _render(thumbnails: true);
    unawaited(Isolate.run(renderShapeSamples).then((shapes) => mounted ? setState(() => _shapes = shapes) : null));
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _render({required bool thumbnails}) async {
    final design = _design;
    if (thumbnails) unawaited(_renderThumbnails(design));
    final request = ++_request;
    final preview = await renderDesignInBackground(design);
    // A newer design can start before this one ends. Show only the newest.
    if (mounted && request == _request) setState(() => _preview = preview);
  }

  Future<void> _renderThumbnails(CodeDesign design) async {
    final request = ++_thumbnailRequest;
    final images = await renderThumbnailsInBackground(design);
    if (mounted && request == _thumbnailRequest) setState(() => _thumbnails = images);
  }

  /// Changes the design. If [thumbnails] is `true`, the change also changes the thumbnails of the presets.
  void _update(CodeDesign design, {bool thumbnails = false, bool wait = false}) {
    setState(() => _design = design);
    _debounce?.cancel();
    _debounce = Timer(wait ? const Duration(milliseconds: 250) : Duration.zero, () => _render(thumbnails: thumbnails));
  }

  void _change(StyleChanges changes) => _update(_design.copyWith(changes: changes));

  Future<void> _copy(String label, String? text) async {
    if (text == null) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$label copied')));
  }

  @override
  Widget build(BuildContext context) {
    final changes = _design.changes;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Create a code'),
        actions: [
          IconButton(
            tooltip: 'Copy the text of the code',
            onPressed: () => _copy('Text', _preview?.content),
            icon: const Icon(Icons.copy),
          ),
          IconButton(
            tooltip: 'Copy the SVG',
            onPressed: () => _copy('SVG', _preview?.svg),
            icon: const Icon(Icons.code),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _PreviewImage(preview: _preview),
          const SizedBox(height: 8),
          for (final note in _preview?.notes ?? const <String>[]) Text(note),
          _Section(
            title: 'Content',
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final kind in ContentKind.values)
                    ChoiceChip(
                      label: Text(kind.label),
                      selected: _design.kind == kind,
                      onSelected: (_) => _update(_design.copyWith(kind: kind), thumbnails: true),
                    ),
                ],
              ),
              for (final field in _design.kind.fields)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: TextFormField(
                    key: ValueKey('${_design.kind.name}-${field.id}'),
                    initialValue: _design.fields[field.id] ?? '',
                    keyboardType: _keyboardOf(field.type),
                    maxLines: field.type == FieldType.multiline ? 3 : 1,
                    minLines: 1,
                    decoration: InputDecoration(labelText: field.label, border: const OutlineInputBorder()),
                    onChanged: (value) => _update(
                      _design.copyWith(fields: {..._design.fields, field.id: value}),
                      thumbnails: true,
                      wait: true,
                    ),
                  ),
                ),
            ],
          ),
          _Section(
            title: 'Theme',
            children: [
              for (final MapEntry(key: group, value: styles) in styleGroups.entries) ...[
                Text(group),
                GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 0.82,
                  children: [
                    for (final name in styles.keys)
                      _ImageTile(
                        image: _thumbnails[name],
                        label: styleLabel(group, name),
                        selected: _design.preset == name,
                        onTap: () => _update(_design.copyWith(preset: name, changes: const StyleChanges())),
                      ),
                  ],
                ),
              ],
            ],
          ),
          _Section(
            title: 'Style',
            trailing: TextButton(onPressed: () => _change(const StyleChanges()), child: const Text('Use the theme')),
            children: [
              const Text('Module shape'),
              _ShapeRow(
                images: {for (final MapEntry(:key, :value) in (_shapes?.modules ?? const {}).entries) key.name: value},
                selected: changes.shape?.name,
                onSelected: (name) => _change(_with(changes, shape: QrModuleShape.values.byName(name))),
              ),
              const Text('Finder shape'),
              _ShapeRow(
                images: {for (final MapEntry(:key, :value) in (_shapes?.finders ?? const {}).entries) key.name: value},
                selected: changes.ring?.name,
                onSelected: (name) {
                  final shape = QrFinderShape.values.byName(name);
                  _change(_with(changes, ring: shape, center: shape));
                },
              ),
              Text('Module size: ${(changes.size ?? _design.style.modules.size).toStringAsFixed(2)}'),
              Slider(
                min: 0.5,
                max: 1,
                divisions: 10,
                value: (changes.size ?? _design.style.modules.size).clamp(0.5, 1),
                onChanged: (size) => _change(_with(changes, size: size)),
              ),
              const Text('Color'),
              _Swatches(
                colors: moduleColors,
                selected: changes.color,
                onSelected: (c) => _change(_with(changes, color: c)),
              ),
              const Text('Background'),
              _Swatches(
                colors: backgroundColors,
                selected: changes.background,
                onSelected: (c) => _change(_with(changes, background: c)),
              ),
            ],
          ),
          _Section(
            title: 'Extras',
            children: [
              SegmentedButton<ErrorCorrection>(
                segments: [
                  for (final level in ErrorCorrection.values)
                    ButtonSegment(value: level, label: Text(level.name[0].toUpperCase())),
                ],
                selected: {_design.ecc},
                onSelectionChanged: (levels) => _update(_design.copyWith(ecc: levels.first), thumbnails: true),
              ),
              const Text('Error correction. A logo can make it higher.'),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Logo in the middle'),
                value: _design.withLogo,
                onChanged: (on) => _update(_design.copyWith(withLogo: on), thumbnails: true),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Picture through the code'),
                value: _design.withPicture,
                onChanged: (on) => _update(_design.copyWith(withPicture: on), thumbnails: true),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Returns [changes] with the given values. The other values stay.
StyleChanges _with(
  StyleChanges changes, {
  QrModuleShape? shape,
  double? size,
  QrFinderShape? ring,
  QrFinderShape? center,
  QrColor? color,
  QrColor? background,
}) => StyleChanges(
  shape: shape ?? changes.shape,
  size: size ?? changes.size,
  ring: ring ?? changes.ring,
  center: center ?? changes.center,
  color: color ?? changes.color,
  background: background ?? changes.background,
);

TextInputType _keyboardOf(FieldType type) => switch (type) {
  FieldType.text => TextInputType.text,
  FieldType.multiline => TextInputType.multiline,
  FieldType.number => const TextInputType.numberWithOptions(decimal: true, signed: true),
  FieldType.phone => TextInputType.phone,
  FieldType.email => TextInputType.emailAddress,
  FieldType.dateTime => TextInputType.datetime,
};

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children, this.trailing});

  final String title;
  final List<Widget> children;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Row(
          children: [
            Expanded(child: Text(title, style: Theme.of(context).textTheme.titleLarge)),
            ?trailing,
          ],
        ),
        ...children,
      ],
    ),
  );
}

class _PreviewImage extends StatelessWidget {
  const _PreviewImage({required this.preview});

  final DesignPreview? preview;

  @override
  Widget build(BuildContext context) {
    final png = preview?.png;
    return AspectRatio(
      aspectRatio: 1,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: png == null
            ? Center(child: preview == null ? const CircularProgressIndicator() : const Icon(Icons.error_outline))
            : Image.memory(png, gaplessPlayback: true, filterQuality: FilterQuality.medium),
      ),
    );
  }
}

/// A picture with a label under it, and a border if it is selected.
class _ImageTile extends StatelessWidget {
  const _ImageTile({required this.image, required this.label, required this.selected, required this.onTap});

  final Uint8List? image;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? colors.primary : colors.outlineVariant, width: selected ? 3 : 1),
        ),
        child: Column(
          children: [
            Expanded(
              child: image == null
                  ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                  : Image.memory(image!, gaplessPlayback: true),
            ),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }
}

/// A row of shape samples that scrolls from side to side.
class _ShapeRow extends StatelessWidget {
  const _ShapeRow({required this.images, required this.selected, required this.onSelected});

  final Map<String, Uint8List> images;
  final String? selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 112,
    child: ListView(
      scrollDirection: Axis.horizontal,
      children: [
        for (final MapEntry(key: name, value: image) in images.entries)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: SizedBox(
              width: 92,
              child: _ImageTile(image: image, label: name, selected: name == selected, onTap: () => onSelected(name)),
            ),
          ),
      ],
    ),
  );
}

/// A row of round color samples.
class _Swatches extends StatelessWidget {
  const _Swatches({required this.colors, required this.selected, required this.onSelected});

  final List<QrColor> colors;
  final QrColor? selected;
  final ValueChanged<QrColor> onSelected;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 10,
    runSpacing: 10,
    children: [
      for (final color in colors)
        InkWell(
          customBorder: const CircleBorder(),
          onTap: () => onSelected(color),
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Color(color),
              shape: BoxShape.circle,
              border: Border.all(
                color: color == selected ? Theme.of(context).colorScheme.primary : const Color(0xFF9E9E9E),
                width: color == selected ? 4 : 1,
              ),
            ),
          ),
        ),
    ],
  );
}
