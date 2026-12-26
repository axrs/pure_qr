import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';

import 'captured.dart';
import 'create_page.dart';
import 'detail_page.dart';
import 'format.dart';
import 'overlay.dart';
import 'plain_code_page.dart';
import 'results_page.dart';
import 'scan_controller.dart';
import 'settings_sheet.dart';
import 'stats_page.dart';

/// The color of the panels over the camera preview.
const _panelColor = Color(0xE61E1F22);

/// The first screen: the camera, a box around each code, the statistics and quick toggles.
class ScannerPage extends StatelessWidget {
  /// Creates the screen of [controller].
  const ScannerPage({required this.controller, super.key});

  /// The controller of the camera and the decoder.
  final ScanController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(child: _CameraView(controller: controller)),
          Positioned(top: 0, left: 0, right: 0, child: _TopBar(controller: controller)),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _QuickToggles(controller: controller),
                _CapturedPanel(controller: controller),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _CameraView extends StatelessWidget {
  const _CameraView({required this.controller});

  final ScanController controller;

  @override
  Widget build(BuildContext context) {
    final camera = controller.camera;
    if (controller.error case final error?) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            error,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white),
          ),
        ),
      );
    }
    final previewSize = camera?.value.previewSize;
    if (camera == null || !camera.value.isInitialized || previewSize == null) {
      return const Center(child: CircularProgressIndicator());
    }
    // The preview size is for the sensor, which is in landscape. The screen is in portrait.
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: previewSize.height,
          height: previewSize.width,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CameraPreview(camera),
              CustomPaint(
                painter: CodeOverlayPainter(
                  results: controller.inView,
                  captured: controller.captured,
                  frameSize: controller.frameSize,
                  rotation: controller.rotation,
                  now: DateTime.now(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.controller});

  final ScanController controller;

  @override
  Widget build(BuildContext context) {
    final stats = controller.stats;
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xB3000000), Color(0x00000000)],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'pure_qr',
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w500, color: Colors.white),
                    ),
                  ),
                  IconButton(
                    tooltip: controller.isFlashOn ? 'Flash off' : 'Flash on',
                    color: Colors.white,
                    onPressed: controller.toggleFlash,
                    icon: Icon(controller.isFlashOn ? Icons.flash_on : Icons.flash_off),
                  ),
                  IconButton(
                    tooltip: 'Create a styled QR code',
                    color: Colors.white,
                    onPressed: () => _open(context, const CreatePage()),
                    icon: const Icon(Icons.qr_code_2),
                  ),
                  IconButton(
                    tooltip: 'Create any kind of code',
                    color: Colors.white,
                    onPressed: () => _open(context, PlainCodePage(controller: controller)),
                    icon: const Icon(Icons.barcode_reader),
                  ),
                  IconButton(
                    tooltip: 'Statistics',
                    color: Colors.white,
                    onPressed: () => _open(context, StatsPage(controller: controller)),
                    icon: const Icon(Icons.bar_chart),
                  ),
                  IconButton(
                    tooltip: 'Settings',
                    color: Colors.white,
                    onPressed: () => showSettingsSheet(context, controller),
                    icon: const Icon(Icons.tune),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _open(context, StatsPage(controller: controller)),
                child: Row(
                  spacing: 8,
                  children: [
                    _Tile(value: formatMs(stats.medianMs), label: 'decode / frame'),
                    _Tile(value: stats.framesPerSecond(DateTime.now()).toStringAsFixed(1), label: 'frames / s'),
                    _Tile(value: '${controller.inView.length}', label: 'codes in view'),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(color: _panelColor, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: const TextStyle(fontSize: 17, color: Colors.white, fontFeatures: [FontFeature.tabularFigures()]),
          ),
          Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFFC4C7C5))),
        ],
      ),
    ),
  );
}

class _QuickToggles extends StatelessWidget {
  const _QuickToggles({required this.controller});

  final ScanController controller;

  @override
  Widget build(BuildContext context) {
    final settings = controller.settings;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          ActionChip(
            avatar: const Icon(Icons.center_focus_strong, size: 18),
            label: Text('Looks for: ${settings.typesLabel}'),
            onPressed: () => showSettingsSheet(context, controller),
            backgroundColor: _panelColor,
            visualDensity: VisualDensity.compact,
          ),
          DecoratedBox(
            decoration: BoxDecoration(color: _panelColor, borderRadius: BorderRadius.circular(20)),
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('All codes')),
                ButtonSegment(value: true, label: Text('First code')),
              ],
              selected: {settings.stopAtFirst},
              onSelectionChanged: (value) => controller.update(settings.copyWith(stopAtFirst: value.first)),
              style: const ButtonStyle(visualDensity: VisualDensity.compact),
            ),
          ),
          _Toggle(
            label: 'Unique only',
            selected: settings.uniqueOnly,
            onSelected: settings.stopAtFirst
                ? null
                : (value) => controller.update(settings.copyWith(uniqueOnly: value)),
          ),
          _Toggle(
            label: 'Worker isolate',
            selected: settings.useWorker,
            onSelected: (value) => controller.update(settings.copyWith(useWorker: value)),
          ),
        ],
      ),
    );
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle({required this.label, required this.selected, required this.onSelected});

  final String label;
  final bool selected;
  final ValueChanged<bool>? onSelected;

  @override
  Widget build(BuildContext context) => FilterChip(
    label: Text(label),
    selected: selected,
    onSelected: onSelected,
    backgroundColor: _panelColor,
    visualDensity: VisualDensity.compact,
  );
}

class _CapturedPanel extends StatelessWidget {
  const _CapturedPanel({required this.controller});

  final ScanController controller;

  @override
  Widget build(BuildContext context) {
    final codes = controller.captured.codes;
    final now = DateTime.now();
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainer,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 16, right: 8),
                child: Row(
                  children: [
                    Expanded(child: Text('Captured · ${codes.length}', style: Theme.of(context).textTheme.titleMedium)),
                    TextButton(
                      onPressed: () => _open(context, ResultsPage(controller: controller)),
                      child: const Text('View all'),
                    ),
                  ],
                ),
              ),
              if (codes.isEmpty)
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 24),
                  child: Text('Point the camera at one or more codes. Tap "Looks for" to select their kinds.'),
                ),
              for (final code in codes.take(2))
                ListTile(
                  dense: true,
                  leading: Icon(Icons.circle, size: 10, color: _isInView(code) ? newCodeColor : Colors.grey),
                  title: Text(code.text, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text('${code.type.label} · ${ageOf(code.lastSeen, now)}'),
                  onTap: () => _open(context, DetailPage(controller: controller, codeKey: code.key)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  bool _isInView(CapturedCode code) => controller.inView.any((result) => result.key == code.key);
}

void _open(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
