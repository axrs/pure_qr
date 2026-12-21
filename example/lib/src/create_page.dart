import 'dart:isolate';

import 'package:material_ui/material_ui.dart';
import 'package:pure_qr/pure_qr.dart';

import 'design.dart';

/// A page that makes a styled code from text, Wi-Fi details, a telephone number or an email address.
class CreatePage extends StatefulWidget {
  /// Creates the page.
  const CreatePage({super.key});

  @override
  State<CreatePage> createState() => _CreatePageState();
}

class _CreatePageState extends State<CreatePage> {
  CodeDesign _design = const CodeDesign();
  DesignPreview? _preview;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _render();
  }

  Future<void> _render() async {
    final request = ++_request;
    final design = _design;
    final preview = await Isolate.run(() => renderDesign(design));
    // A newer design can start before this one ends. Show only the newest.
    if (mounted && request == _request) setState(() => _preview = preview);
  }

  void _update(CodeDesign design) {
    setState(() => _design = design);
    _render();
  }

  @override
  Widget build(BuildContext context) {
    final secondaryLabel = _design.secondaryLabel;
    return Scaffold(
      appBar: AppBar(title: const Text('Create a code')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _PreviewImage(preview: _preview),
          const SizedBox(height: 16),
          SegmentedButton<ContentKind>(
            showSelectedIcon: false,
            segments: [for (final kind in ContentKind.values) ButtonSegment(value: kind, label: Text(kind.label))],
            selected: {_design.kind},
            onSelectionChanged: (kinds) => _update(_design.copyWith(kind: kinds.first, text: '', secondary: '')),
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: ValueKey('text-${_design.kind}'),
            decoration: InputDecoration(labelText: _design.textLabel, border: const OutlineInputBorder()),
            initialValue: _design.text,
            onChanged: (value) => _update(_design.copyWith(text: value)),
          ),
          if (secondaryLabel != null) ...[
            const SizedBox(height: 12),
            TextFormField(
              key: ValueKey('secondary-${_design.kind}'),
              decoration: InputDecoration(labelText: secondaryLabel, border: const OutlineInputBorder()),
              onChanged: (value) => _update(_design.copyWith(secondary: value)),
            ),
          ],
          const SizedBox(height: 16),
          Text('Style', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final name in QrStylePresets.all.keys)
                ChoiceChip(
                  label: Text(name),
                  selected: _design.preset == name,
                  onSelected: (_) => _update(_design.copyWith(preset: name)),
                ),
            ],
          ),
          const SizedBox(height: 16),
          for (final note in _preview?.notes ?? const <String>[])
            Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(note)),
        ],
      ),
    );
  }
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
