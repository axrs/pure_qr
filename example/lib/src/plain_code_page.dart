import 'dart:isolate';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_qr/pure_qr.dart';

import 'code_type.dart';
import 'plain_code.dart';
import 'result_image.dart';
import 'scan_controller.dart';

/// A page that makes a black and white code of any kind that the app can scan.
class PlainCodePage extends StatefulWidget {
  /// Creates the page.
  const PlainCodePage({required this.controller, super.key});

  /// The controller of the camera and the decoder. The page can add a kind to its settings.
  final ScanController controller;

  @override
  State<PlainCodePage> createState() => _PlainCodePageState();
}

class _PlainCodePageState extends State<PlainCodePage> {
  final TextEditingController _text = TextEditingController(text: CodeType.ean13.sample);
  CodeType _type = CodeType.ean13;
  bool _showText = true;
  PlainCode? _code;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _render();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _render() async {
    final request = ++_request;
    final code = await _encodeInBackground(_type, _text.text, showText: _showText);
    // A newer text can start before this one ends. Show only the newest.
    if (mounted && request == _request) setState(() => _code = code);
  }

  void _select(CodeType type) {
    setState(() => _type = type);
    _text.text = type.sample;
    _render();
  }

  void _scan() {
    final settings = widget.controller.settings;
    widget.controller.update(settings.copyWith(types: {...settings.types, _type}));
  }

  Future<void> _copy() async {
    final svg = _code?.svg;
    if (svg == null) return;
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: svg));
    messenger.showSnackBar(const SnackBar(content: Text('SVG copied')));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Create any kind of code'),
      actions: [
        IconButton(tooltip: 'Copy the SVG', onPressed: _code?.svg == null ? null : _copy, icon: const Icon(Icons.code)),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _Preview(code: _code),
        const SizedBox(height: 16),
        TextField(
          controller: _text,
          decoration: InputDecoration(
            labelText: _type.group == CodeGroup.marker ? 'Number of the marker' : 'Text of the ${_type.label}',
            border: const OutlineInputBorder(),
          ),
          onChanged: (_) => _render(),
        ),
        if (_type.group == CodeGroup.barcode)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Text below the bars'),
            value: _showText,
            onChanged: (value) {
              setState(() => _showText = value);
              _render();
            },
          ),
        const SizedBox(height: 8),
        ListenableBuilder(
          listenable: widget.controller,
          builder: (context, _) {
            final isOn = widget.controller.settings.types.contains(_type);
            return FilledButton.tonalIcon(
              onPressed: isOn ? null : _scan,
              icon: Icon(isOn ? Icons.check : Icons.center_focus_strong),
              label: Text(isOn ? 'The camera looks for this kind' : 'Let the camera look for this kind'),
            );
          },
        ),
        for (final group in CodeGroup.values) ...[
          Padding(
            padding: const EdgeInsets.only(top: 20, bottom: 8),
            child: Text(group.label, style: Theme.of(context).textTheme.titleMedium),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final type in CodeType.of(group))
                ChoiceChip(label: Text(type.label), selected: type == _type, onSelected: (_) => _select(type)),
            ],
          ),
        ],
      ],
    ),
  );
}

/// The function is not in the class, so the isolate gets only the values that it needs.
Future<PlainCode> _encodeInBackground(CodeType type, String text, {required bool showText}) =>
    Isolate.run(() => encodePlain(type, text, showText: showText));

class _Preview extends StatelessWidget {
  const _Preview({required this.code});

  final PlainCode? code;

  @override
  Widget build(BuildContext context) {
    final image = code?.image;
    return Card(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: 260,
        child: Center(
          child: switch (code?.error) {
            final error? => Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                error,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFFB3261E)),
              ),
            ),
            null when image == null => const CircularProgressIndicator(),
            null => ResultImageView(
              image: QrResultImage(
                width: image!.width,
                height: image.height,
                data: image.bytes,
                format: QrResultImageFormat.grayscale,
                mode: QrResultImageMode.modules,
                sourceRect: QrRect(left: 0, top: 0, width: image.width, height: image.height),
                bytesPerRow: image.bytesPerRow,
                pixelStride: 1,
              ),
              size: null,
              filterQuality: FilterQuality.medium,
            ),
          },
        ),
      ),
    );
  }
}
