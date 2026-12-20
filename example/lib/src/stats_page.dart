import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'format.dart';
import 'overlay.dart';
import 'scan_controller.dart';

/// A decode that is slower than this is drawn in another color, in milliseconds.
const _slowMs = 1.5;

/// The statistics of the decoder: times, frames per second, codes per frame, and saved runs to compare settings.
class StatsPage extends StatelessWidget {
  /// Creates the statistics of [controller].
  const StatsPage({required this.controller, super.key});

  /// The controller of the camera and the decoder.
  final ScanController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final stats = controller.stats;
      final codesPerFrame = stats.codesPerFrame;
      return Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Statistics'),
              Text(controller.settings.label, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
          actions: [
            IconButton(tooltip: 'Start again', onPressed: controller.resetStats, icon: const Icon(Icons.restart_alt)),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              spacing: 8,
              children: [
                _Tile(value: formatMs(stats.medianMs), label: 'median'),
                _Tile(value: formatMs(stats.p95Ms), label: '95th pct'),
                _Tile(value: stats.framesPerSecond(DateTime.now()).toStringAsFixed(1), label: 'frames/s'),
                _Tile(value: codesPerFrame == null ? '–' : codesPerFrame.toStringAsFixed(1), label: 'codes/frame'),
              ],
            ),
            const SizedBox(height: 12),
            _Section(
              title: 'Decode time of the last 60 frames',
              child: _Bars(values: stats.recentDecodeMs(), median: stats.medianMs),
            ),
            _Section(
              title: 'One frame, step by step',
              child: _Steps(
                steps: [
                  (controller.settings.useWorker ? 'Copy the Y plane' : 'Wrap the Y plane', stats.copyMs),
                  (controller.settings.useWorker ? 'Decode in the worker' : 'Decode', stats.decodeMs),
                ],
              ),
            ),
            _Section(
              title: 'Compare settings',
              action: TextButton.icon(
                onPressed: stats.medianMs == null ? null : controller.saveRun,
                icon: const Icon(Icons.add),
                label: const Text('Save this run'),
              ),
              child: _Runs(controller: controller),
            ),
          ],
        ),
      );
    },
  );
}

class _Tile extends StatelessWidget {
  const _Tile({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Card.filled(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(child: Text(value, style: Theme.of(context).textTheme.titleMedium)),
            Text(label, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    ),
  );
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child, this.action});

  final String title;
  final Widget child;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Card.filled(
    margin: const EdgeInsets.only(bottom: 12),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: Theme.of(context).textTheme.titleSmall)),
              ?action,
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    ),
  );
}

/// A bar for each frame. A bar that is much higher than the median has another color.
class _Bars extends StatelessWidget {
  const _Bars({required this.values, required this.median});

  final List<double> values;
  final double? median;

  @override
  Widget build(BuildContext context) {
    final median = this.median;
    if (values.isEmpty || median == null) {
      return const SizedBox(height: 92, child: Center(child: Text('No frames yet.')));
    }
    final highest = values.reduce(math.max);
    final color = Theme.of(context).colorScheme.primary;
    return Semantics(
      label: 'Decode time of each frame. The median is ${formatMs(median)}.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 92,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: 2,
              children: [
                for (final value in values)
                  Expanded(
                    child: FractionallySizedBox(
                      heightFactor: value / highest,
                      child: ColoredBox(color: value > median * _slowMs ? seenCodeColor : color),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Text('oldest', style: Theme.of(context).textTheme.bodySmall),
              const Spacer(),
              Text(
                'highest ${formatMs(highest)} · median ${formatMs(median)}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const Spacer(),
              Text('now', style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ],
      ),
    );
  }
}

class _Steps extends StatelessWidget {
  const _Steps({required this.steps});

  final List<(String, double?)> steps;

  @override
  Widget build(BuildContext context) {
    final total = steps.fold(0.0, (sum, step) => sum + (step.$2 ?? 0));
    return Column(
      children: [
        for (final (name, ms) in steps)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                SizedBox(width: 150, child: Text(name)),
                Expanded(
                  child: LinearProgressIndicator(
                    value: total == 0 || ms == null ? 0 : ms / total,
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                SizedBox(width: 64, child: Text(formatMs(ms), textAlign: TextAlign.end)),
              ],
            ),
          ),
      ],
    );
  }
}

class _Runs extends StatelessWidget {
  const _Runs({required this.controller});

  final ScanController controller;

  @override
  Widget build(BuildContext context) {
    final stats = controller.stats;
    final rows = [
      (label: 'Now: ${controller.settings.label}', medianMs: stats.medianMs, codesPerFrame: stats.codesPerFrame),
      for (final run in stats.saved.reversed)
        (label: run.label, medianMs: run.medianMs, codesPerFrame: run.codesPerFrame),
    ];
    return Table(
      columnWidths: const {0: FlexColumnWidth(), 1: IntrinsicColumnWidth(), 2: IntrinsicColumnWidth()},
      children: [
        TableRow(
          children: [
            for (final title in ['Settings', 'Median', '  Codes/frame']) _Cell(title, isHeader: true),
          ],
        ),
        for (final row in rows)
          TableRow(
            children: [
              _Cell(row.label),
              _Cell(formatMs(row.medianMs), end: true),
              _Cell(row.codesPerFrame?.toStringAsFixed(1) ?? '–', end: true),
            ],
          ),
      ],
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell(this.text, {this.isHeader = false, this.end = false});

  final String text;
  final bool isHeader;
  final bool end;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Text(
      text,
      textAlign: end || isHeader && text != 'Settings' ? TextAlign.end : TextAlign.start,
      style: isHeader ? Theme.of(context).textTheme.bodySmall : null,
    ),
  );
}
