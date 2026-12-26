import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_qr_example/src/code_type.dart';
import 'package:pure_qr_example/src/plain_code_page.dart';
import 'package:pure_qr_example/src/result_image.dart';
import 'package:pure_qr_example/src/scan_controller.dart';
import 'package:pure_qr_example/src/settings_sheet.dart';

/// Lets the background isolate of the page end, then builds the frames.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump(const Duration(milliseconds: 300));
  }
}

void _usePhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('the page shows a code of each kind, an error, and lets the camera look for the kind', (tester) async {
    _usePhone(tester);
    final controller = ScanController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(home: PlainCodePage(controller: controller)));
    await _settle(tester);

    expect(find.byType(ResultImageView), findsOneWidget);
    expect(find.text('Text below the bars'), findsOneWidget);

    await tester.tap(find.text('Let the camera look for this kind'));
    await tester.pump();
    expect(controller.settings.types, {CodeType.qr, CodeType.ean13});
    expect(find.text('The camera looks for this kind'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'abc');
    await _settle(tester);
    expect(find.byType(ResultImageView), findsNothing);

    await tester.scrollUntilVisible(find.text('Aztec'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Aztec'));
    await _settle(tester);
    await tester.drag(find.byType(ListView), const Offset(0, 2000));
    await _settle(tester);
    expect(find.byType(ResultImageView), findsOneWidget);
    expect(find.text('Text below the bars'), findsNothing);
    expect(find.text(CodeType.aztec.sample), findsOneWidget);
  });

  testWidgets('the settings select one kind or a full group', (tester) async {
    _usePhone(tester);
    final controller = ScanController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) =>
              TextButton(onPressed: () => showSettingsSheet(context, controller), child: const Text('Open')),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('All Barcodes'));
    await tester.pumpAndSettle();
    expect(controller.settings.types, {CodeType.qr, ...CodeType.of(CodeGroup.barcode)});

    await tester.tap(find.text('Barcodes'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Pharmacode'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pharmacode'));
    await tester.pumpAndSettle();
    expect(controller.settings.types, isNot(contains(CodeType.pharmacode)));
  });
}
