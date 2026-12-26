import 'package:camera/camera.dart' show ResolutionPreset;
import 'package:material_ui/material_ui.dart';
import 'package:pure_qr/pure_qr.dart';

import 'code_type.dart';
import 'format.dart';
import 'scan_controller.dart';
import 'settings.dart';
import 'timing.dart';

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
        const _Heading('Kinds of code'),
        _Kinds(
          settings: settings,
          onChanged: (types) => update(settings.copyWith(types: types)),
        ),
        const _Heading('Decode'),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('All codes')),
            ButtonSegment(value: true, label: Text('First code')),
          ],
          selected: {settings.stopAtFirst},
          onSelectionChanged: (value) => update(settings.copyWith(stopAtFirst: value.first)),
        ),
        const SizedBox(height: 4),
        Text('stopAtFirst · "First code" is faster when one code is enough', style: hint),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Unique only'),
          subtitle: const Text('uniqueOnly · one result for each text'),
          value: settings.uniqueOnly,
          onChanged: settings.stopAtFirst ? null : (value) => update(settings.copyWith(uniqueOnly: value)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Decode in a worker isolate'),
          subtitle: const Text('QrWorker · the preview stays smooth'),
          value: settings.useWorker,
          onChanged: (value) => update(settings.copyWith(useWorker: value)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Video mode'),
          subtitle: const Text('QrVideoDecoder · faster frames; tiny, pale or damaged QR codes can need more of them'),
          value: settings.isVideo,
          onChanged: (value) => update(settings.copyWith(isVideo: value)),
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
        _DecodeTimes(controller: controller),
        const SizedBox(height: 12),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Auto frame rate'),
          subtitle: const Text('Decode the next frame as soon as the last decode ends'),
          value: settings.isAutoFramesPerSecond,
          onChanged: (value) =>
              update(settings.copyWith(maxFramesPerSecond: value ? autoFramesPerSecond : _suggestedRate(controller))),
        ),
        if (!settings.isAutoFramesPerSecond) ...[
          Row(
            children: [
              const Expanded(child: Text('Decode at most')),
              Text('${settings.maxFramesPerSecond} frames / s'),
            ],
          ),
          Slider(
            min: 1,
            max: maxCameraFramesPerSecond.toDouble(),
            divisions: maxCameraFramesPerSecond - 1,
            value: settings.maxFramesPerSecond.toDouble(),
            label: '${settings.maxFramesPerSecond}',
            onChanged: (value) => update(settings.copyWith(maxFramesPerSecond: value.round())),
          ),
        ],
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

/// The kinds of code that the app looks for, in groups.
class _Kinds extends StatelessWidget {
  const _Kinds({required this.settings, required this.onChanged});

  final ScanSettings settings;
  final ValueChanged<Set<CodeType>> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final group in CodeGroup.values) _tileOf(group),
      Text(
        'Select only the kinds that you need. All of them need much more time for each frame. A Pharmacode has no '
        'check, so other printed lines can look like one.',
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ],
  );

  Widget _tileOf(CodeGroup group) {
    final selected = settings.types;
    final types = CodeType.of(group);
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      shape: const Border(),
      title: Text(group.label),
      subtitle: Text('${types.where(selected.contains).length} of ${types.length}'),
      childrenPadding: const EdgeInsets.only(bottom: 12),
      leading: Checkbox(
        semanticLabel: 'All ${group.label}',
        value: types.every(selected.contains),
        onChanged: (isOn) => onChanged(isOn ?? false ? {...selected, ...types} : selected.difference(types.toSet())),
      ),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final type in types)
              FilterChip(
                label: Text(type.label),
                selected: selected.contains(type),
                onSelected: (isOn) => onChanged(isOn ? {...selected, type} : selected.difference({type})),
              ),
          ],
        ),
      ],
    );
  }
}

/// Gives the rate that the measured decode time of the resolution allows, or [defaultFramesPerSecond] if the app did
/// not measure it.
int _suggestedRate(ScanController controller) {
  final time = controller.decodeTimes[controller.settings.resolution];
  return time == null ? defaultFramesPerSecond : framesPerSecondFor(time);
}

/// The decode time of a test frame at each resolution, and the frame rate that it allows.
class _DecodeTimes extends StatelessWidget {
  const _DecodeTimes({required this.controller});

  final ScanController controller;

  @override
  Widget build(BuildContext context) {
    final times = controller.decodeTimes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(child: Text('Decode time on this phone')),
            TextButton(
              onPressed: controller.isMeasuring ? null : controller.measureDecodeTimes,
              child: Text(controller.isMeasuring ? 'Measuring…' : (times.isEmpty ? 'Measure' : 'Measure again')),
            ),
          ],
        ),
        Table(
          columnWidths: const {0: FlexColumnWidth(), 1: FlexColumnWidth(), 2: FlexColumnWidth(1.4)},
          children: [for (final resolution in frameSizes.keys) _rowOf(resolution, times[resolution])],
        ),
        const SizedBox(height: 4),
        Text(
          'The median of 5 decodes of one QR code in a test frame, with the decode settings above. Max is 12 MP. '
          'With the worker, the app can decode about this number of frames each second.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }

  /// The row of [resolution]. The row of the resolution of the settings is bold.
  TableRow _rowOf(ResolutionPreset resolution, Duration? time) {
    final style = resolution == controller.settings.resolution ? const TextStyle(fontWeight: FontWeight.bold) : null;
    final ms = time == null ? null : time.inMicroseconds / Duration.microsecondsPerMillisecond;
    return TableRow(
      children: [
        Text(resolutionLabels[resolution] ?? resolution.name, style: style),
        Text(formatMs(ms), style: style),
        Text(time == null ? '' : 'up to ${framesPerSecondFor(time)} frames / s', style: style),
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
