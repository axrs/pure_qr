import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_qr_example/src/engine.dart';
import 'package:pure_qr_example/src/results_page.dart';
import 'package:pure_qr_example/src/scan_controller.dart';
import 'package:pure_qr_example/src/settings.dart';

import 'helpers.dart';

void main() {
  testWidgets('the list shows each code and the search hides the others', (tester) async {
    final controller = ScanController();
    addTearDown(controller.dispose);
    final now = DateTime.now();
    for (final text in ['https://example.com', 'SKU-1']) {
      final frame = frameWithCode(text);
      final results = (await tester.runAsync(() => decodeFrame(frame, const ScanSettings(useWorker: false))))!.results;
      controller.captured.addAll(results, at: now, decodeMs: 12);
    }

    await tester.pumpWidget(MaterialApp(home: ResultsPage(controller: controller)));
    await tester.pumpAndSettle();

    expect(find.text('https://example.com'), findsOneWidget);
    expect(find.text('SKU-1'), findsOneWidget);
    expect(find.text('All · 2'), findsOneWidget);

    await tester.enterText(find.byType(SearchBar), 'sku');
    await tester.pumpAndSettle();

    expect(find.text('https://example.com'), findsNothing);
    expect(find.text('SKU-1'), findsOneWidget);
  });
}
