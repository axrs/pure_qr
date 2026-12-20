import 'package:material_ui/material_ui.dart';
import 'package:pure_qr/pure_qr.dart' hide Point, Size;

import 'scan_controller.dart';
import 'settings.dart';

/// Shows the settings of the decoder in a bottom sheet. Each change applies to the next frame.
Future<void> showSettingsSheet(BuildContext context, ScanController controller) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (context) => DraggableScrollableSheet(
    expand: false,
    initialChildSize: 0.85,
    maxChildSize: 0.95,
    builder: (context, scroll) => ListenableBuilder(
      listenable: controller,
      builder: (context, _) => _SettingsList(controller: controller, scroll: scroll),
    ),
  ),
);

class _SettingsList extends StatelessWidget {
  const _SettingsList({required this.controller, required this.scroll});

  final ScanController controller;
  final ScrollController scroll;

  @override
  Widget build(BuildContext context) {
    final settings = controller.settings;
    void update(ScanSettings next) => controller.update(next);
    final hint = Theme.of(context).textTheme.bodySmall;
    return ListView(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
      children: [
        Row(
          children: [
            Expanded(child: Text('Decoder settings', style: Theme.of(context).textTheme.headlineSmall)),
            TextButton(onPressed: () => update(const ScanSettings()), child: const Text('Reset')),
          ],
        ),
        Text('Changes apply to the next frame. The statistics start again.', style: hint),
        const _Heading('Decode'),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: true, label: Text('decodeMulti')),
            ButtonSegment(value: false, label: Text('decode')),
          ],
          selected: {settings.multi},
          onSelectionChanged: (value) => update(settings.copyWith(multi: value.first)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Unique only'),
          subtitle: const Text('uniqueOnly · one result for each text'),
          value: settings.uniqueOnly,
          onChanged: settings.multi ? (value) => update(settings.copyWith(uniqueOnly: value)) : null,
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Stop at first'),
          subtitle: const Text('stopAtFirst · faster when one code is enough'),
          value: settings.stopAtFirst,
          onChanged: settings.multi ? (value) => update(settings.copyWith(stopAtFirst: value)) : null,
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Decode in a worker isolate'),
          subtitle: const Text('QrWorker · the preview stays smooth'),
          value: settings.useWorker,
          onChanged: (value) => update(settings.copyWith(useWorker: value)),
        ),
        const _Heading('Frames'),
        const Text('Camera resolution'),
        const SizedBox(height: 8),
        SegmentedButton(
          segments: [
            for (final MapEntry(key: preset, value: label) in resolutionLabels.entries)
              ButtonSegment(value: preset, label: Text(label)),
          ],
          selected: {settings.resolution},
          onSelectionChanged: (value) => update(settings.copyWith(resolution: value.first)),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            const Expanded(child: Text('Decode at most')),
            Text('${settings.maxFramesPerSecond} frames / s'),
          ],
        ),
        Slider(
          min: 1,
          max: 30,
          divisions: 29,
          value: settings.maxFramesPerSecond.toDouble(),
          label: '${settings.maxFramesPerSecond}',
          onChanged: (value) => update(settings.copyWith(maxFramesPerSecond: value.round())),
        ),
        Text('Frames that come during a decode are skipped.', style: hint),
        const _Heading('Result image'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final mode in [
              QrResultImageMode.none,
              QrResultImageMode.crop,
              QrResultImageMode.normalized,
              QrResultImageMode.modules,
            ])
              ChoiceChip(
                label: Text(_nameOf(mode)),
                selected: settings.imageMode == mode,
                onSelected: (_) => update(settings.copyWith(imageMode: mode)),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text('QrResultImageMode · the picture on the detail screen. None is fastest.', style: hint),
      ],
    );
  }
}

String _nameOf(QrResultImageMode mode) => '${mode.name[0].toUpperCase()}${mode.name.substring(1)}';

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 8),
    child: Text(
      text.toUpperCase(),
      style: Theme.of(context).textTheme.labelMedium
          ?.copyWith(color: Theme.of(context).colorScheme.primary, letterSpacing: 0.5),
    ),
  );
}
