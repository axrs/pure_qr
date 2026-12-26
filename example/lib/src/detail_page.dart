import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'format.dart';
import 'result_image.dart';
import 'scan_controller.dart';

/// The detail of one captured code: its image, its text and each field of the result.
class DetailPage extends StatelessWidget {
  /// Creates the detail of the code with the key [codeKey].
  const DetailPage({required this.controller, required this.codeKey, super.key});

  /// The controller of the camera and the decoder.
  final ScanController controller;

  /// The value of `CapturedCode.key`.
  final String codeKey;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final code = controller.captured[codeKey];
      if (code == null) {
        return Scaffold(
          appBar: AppBar(),
          body: const Center(child: Text('The list was cleared.')),
        );
      }
      final result = code.latest.qr;
      final image = result?.resultImage;
      final corners = code.latest.corners.map((point) => '(${point.dx.round()},${point.dy.round()})').join(' ');
      final fields = [
        ('Kind', code.type.label),
        if (result != null) ...[
          ('Version', '${result.version} · ${result.size}×${result.size}'),
          ('Error correction', eccLetter(result.ecc)),
          ('Mask', '${result.mask}'),
          ('Module size', '${result.moduleSize.toStringAsFixed(1)} px'),
        ],
        ('Decode time', formatMs(code.decodeMs)),
        ('Reads', '${code.reads}'),
        ('First seen', clockOf(code.firstSeen)),
        ('Corners', corners),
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
              switch (image) {
                _ when result == null => 'Only a QR code has an image.',
                null => 'No image. A sweep makes no images, and the settings can turn them off.',
                _ => 'The ${image.mode.name} image of the last read. Change the mode in the settings.',
              },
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
                    SelectableText(code.text, style: Theme.of(context).textTheme.bodyLarge),
                    const SizedBox(height: 12),
                    FilledButton.tonalIcon(
                      onPressed: () => _copy(context, code.text),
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
