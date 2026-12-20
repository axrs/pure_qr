import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'format.dart';
import 'result_image.dart';
import 'scan_controller.dart';

/// The detail of one captured code: its image, its text and each field of the result.
class DetailPage extends StatelessWidget {
  /// Creates the detail of the code with [text].
  const DetailPage({required this.controller, required this.text, super.key});

  /// The controller of the camera and the decoder.
  final ScanController controller;

  /// The text of the code.
  final String text;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final code = controller.captured[text];
      if (code == null) {
        return Scaffold(
          appBar: AppBar(),
          body: const Center(child: Text('The list was cleared.')),
        );
      }
      final result = code.latest;
      final image = result.resultImage;
      final corners = result.points.map((point) => '(${point.x.round()},${point.y.round()})').join(' ');
      final fields = [
        ('Version', '${result.version} · ${result.size}×${result.size}'),
        ('Error correction', eccLetter(result.ecc)),
        ('Mask', '${result.mask}'),
        ('Module size', '${result.moduleSize.toStringAsFixed(1)} px'),
        ('Decode time', formatMs(code.decodeMs)),
        ('Reads', '${code.reads}'),
        ('First seen', clockOf(code.firstSeen)),
        ('Points', corners),
      ];
      return Scaffold(
        appBar: AppBar(title: const Text('Code detail')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: image == null
                    ? const SizedBox.square(dimension: 176, child: Icon(Icons.qr_code_2, size: 96))
                    : ResultImageView(image: image),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              image == null
                  ? 'No image. Choose an image mode in the settings.'
                  : 'The ${image.mode.name} image of the last read. Change the mode in the settings.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            Card.filled(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Text', style: Theme.of(context).textTheme.labelMedium),
                    const SizedBox(height: 4),
                    SelectableText(result.text, style: Theme.of(context).textTheme.bodyLarge),
                    const SizedBox(height: 12),
                    FilledButton.tonalIcon(
                      onPressed: () => _copy(context, result.text),
                      icon: const Icon(Icons.copy),
                      label: const Text('Copy'),
                    ),
                  ],
                ),
              ),
            ),
            Card.filled(
              child: Column(
                children: [
                  for (final (name, value) in fields) ListTile(dense: true, title: Text(name), trailing: Text(value)),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );

  Future<void> _copy(BuildContext context, String text) async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: text));
    messenger.showSnackBar(const SnackBar(content: Text('Copied')));
  }
}
