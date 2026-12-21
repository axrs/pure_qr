import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_qr/pure_qr.dart';
import 'package:pure_qr_example/src/create_page.dart';

/// Lets the background isolates of the page end, then builds the frames.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump(const Duration(milliseconds: 300));
  }
}

/// Opens the page on a screen with the size of a phone.
Future<void> _open(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const MaterialApp(home: CreatePage()));
  await _settle(tester);
}

Future<void> _scrollTo(WidgetTester tester, Finder finder, {double delta = 300}) async {
  await tester.scrollUntilVisible(finder, delta, scrollable: find.byType(Scrollable).first);
  await _settle(tester);
}

void main() {
  testWidgets('the page shows the code, each kind of content, a thumbnail of each theme, and the shapes', (
    tester,
  ) async {
    await _open(tester);

    expect(find.textContaining('Version '), findsOneWidget);
    await _scrollTo(tester, find.text('Event'));
    for (final kind in ['Text', 'Wi-Fi', 'Call', 'SMS', 'Email', 'WhatsApp', 'Location', 'Contact', 'Event']) {
      expect(find.text(kind), findsOneWidget, reason: kind);
    }
    await _scrollTo(tester, find.text('confetti'));
    expect(find.byType(Image), findsAtLeastNWidgets(QrStylePresets.all.length));
    await _scrollTo(tester, find.text('Module shape'));
    expect(find.text('square'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a kind of content shows its own fields and a new code', (tester) async {
    await _open(tester);
    await _scrollTo(tester, find.text('Wi-Fi'));
    await tester.tap(find.text('Wi-Fi'));
    await _settle(tester);

    expect(find.widgetWithText(TextFormField, 'Network name'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Password'), findsOneWidget);
    await _scrollTo(tester, find.textContaining('Version '), delta: -300);
    expect(find.textContaining('Version '), findsOneWidget);
    expect(find.textContaining('Cannot make'), findsNothing);
  });
}
