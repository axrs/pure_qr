import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_qr_example/src/code_type.dart';
import 'package:pure_qr_example/src/found_code.dart';
import 'package:pure_qr_example/src/scan_controller.dart';
import 'package:pure_qr_example/src/scanner_page.dart';

void main() {
  testWidgets('the first screen fits on a small phone, and shows the kinds and a barcode', (tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final controller = ScanController();
    addTearDown(controller.dispose);
    controller
      ..update(controller.settings.copyWith(types: {CodeType.qr, CodeType.ean13}))
      ..captured.addAll(
        [const FoundCode(type: CodeType.ean13, text: '4006381333931', corners: [])],
        at: DateTime.now(),
        decodeMs: 20,
      );

    await tester.pumpWidget(MaterialApp(home: ScannerPage(controller: controller)));
    await tester.pump();

    // The test fails by itself if a row is too wide for the screen.
    expect(find.text('Looks for: 2 kinds'), findsOneWidget);
    expect(find.text('EAN-13 · now'), findsOneWidget);

    await tester.tap(find.byTooltip('Create any kind of code'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Text of the EAN-13'), findsOneWidget);

    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('EAN-13 · now'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Only a QR code has an image.'), findsOneWidget);
    expect(find.text('4006381333931'), findsWidgets);
  });
}
