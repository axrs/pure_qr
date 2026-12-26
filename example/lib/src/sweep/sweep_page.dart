import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../camera_view.dart';
import '../detail_page.dart';
import '../scan_controller.dart';
import '../settings_sheet.dart';
import 'sweep_map.dart';
import 'sweep_overlay.dart';
import 'sweep_tracker.dart';

/// The height of the list of the codes.
const _listHeight = 190.0;

/// A screen to move the camera over many codes and back. Each code keeps its box at its position.
class SweepPage extends StatefulWidget {
  /// Creates the screen of [controller].
  const SweepPage({required this.controller, super.key});

  /// The controller of the camera and the decoder.
  final ScanController controller;

  @override
  State<SweepPage> createState() => _SweepPageState();
}

class _SweepPageState extends State<SweepPage> {
  late final SweepTracker _tracker = widget.controller.startSweep();

  @override
  void dispose() {
    unawaited(widget.controller.stopSweep());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) => Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Sweep'),
        actions: [
          IconButton(
            tooltip: widget.controller.isFlashOn ? 'Flash off' : 'Flash on',
            onPressed: widget.controller.toggleFlash,
            icon: Icon(widget.controller.isFlashOn ? Icons.flash_on : Icons.flash_off),
          ),
          IconButton(
            tooltip: 'Start again',
            onPressed: () => setState(_tracker.clear),
            icon: const Icon(Icons.restart_alt),
          ),
          IconButton(
            tooltip: 'Settings',
            onPressed: () => showSettingsSheet(context, widget.controller),
            icon: const Icon(Icons.tune),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SizedBox.expand(
              child: CameraView(controller: widget.controller, painter: SweepPainter(_tracker)),
            ),
          ),
          SweepPanel(
            tracker: _tracker,
            onOpen: (code) => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => DetailPage(controller: widget.controller, codeKey: code.key),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// The number of codes, a hint, and the list of the codes, the last find first.
class SweepPanel extends StatelessWidget {
  /// Creates the panel for the codes of [tracker]. A tap on a code calls [onOpen].
  const SweepPanel({required this.tracker, required this.onOpen, super.key});

  /// The tracker with the codes.
  final SweepTracker tracker;

  /// The function for a tap on a code.
  final ValueChanged<PlacedCode> onOpen;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: tracker,
    builder: (context, _) {
      final codes = tracker.map.codes.reversed.toList();
      final now = DateTime.now();
      return Material(
        color: Theme.of(context).colorScheme.surfaceContainer,
        child: SafeArea(
          top: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Text('Found · ${codes.length}', style: Theme.of(context).textTheme.titleMedium),
              ),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text(_hintOf(tracker))),
              SizedBox(
                height: _listHeight,
                child: ListView.builder(
                  itemCount: codes.length,
                  itemBuilder: (context, index) => _CodeTile(codes[index], now: now, onOpen: onOpen),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

String _hintOf(SweepTracker tracker) {
  if (tracker.isTooFast) return 'Too fast. Slow down, or the app can miss codes.';
  if (tracker.map.codes.isEmpty) return 'Move the phone slowly over the codes, and then back.';
  if (tracker.isLost) return 'Position lost. Point at a code that you found before.';
  return 'A dot at the side shows where the other codes are.';
}

class _CodeTile extends StatelessWidget {
  const _CodeTile(this.code, {required this.now, required this.onOpen});

  final PlacedCode code;
  final DateTime now;
  final ValueChanged<PlacedCode> onOpen;

  @override
  Widget build(BuildContext context) => ListTile(
    dense: true,
    leading: CircleAvatar(
      radius: 14,
      backgroundColor: colorOf(code, now),
      foregroundColor: const Color(0xFF0A1F12),
      child: Text('${code.number}', style: const TextStyle(fontSize: 12)),
    ),
    title: Text(code.text, maxLines: 1, overflow: TextOverflow.ellipsis),
    subtitle: Text(code.type.label),
    onTap: () => onOpen(code),
  );
}
