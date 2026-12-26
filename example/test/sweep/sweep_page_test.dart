import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_qr_example/src/code_type.dart';
import 'package:pure_qr_example/src/found_code.dart';
import 'package:pure_qr_example/src/scan_controller.dart';
import 'package:pure_qr_example/src/scanner_page.dart';
import 'package:pure_qr_example/src/sweep/lens.dart';
import 'package:pure_qr_example/src/sweep/phone_motion.dart';
import 'package:pure_qr_example/src/sweep/space.dart';
import 'package:pure_qr_example/src/sweep/sweep_overlay.dart';
import 'package:pure_qr_example/src/sweep/sweep_page.dart';
import 'package:pure_qr_example/src/sweep/sweep_tracker.dart';

import '../helpers.dart';

final _lens = Lens(frameSize: const Size(640, 360), rotation: 90);

/// Returns the code number [index] of a row of codes in the frame.
FoundCode _codeAt(int index, String text) => FoundCode(
  type: CodeType.ean13,
  text: text,
  corners: [
    for (final (x, y) in const [(0, 0), (40, 0), (40, 40), (0, 40)]) Offset(40.0 + index * 80 + x, 280.0 + y),
  ],
);

/// Returns a tracker with the codes [texts] in its map.
SweepTracker _trackerWith(List<String> texts) => SweepTracker()
  ..addFrame(emptyFrame(width: 640, height: 360), lens: _lens, at: DateTime(2026))
  ..addFound([for (final (i, text) in texts.indexed) _codeAt(i, text)], at: DateTime(2026));

/// Returns the area of the pixels that the overlay draws on an empty picture.
Future<Rect> _drawnArea(SweepTracker tracker) async {
  const size = Size(360, 640);
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder)..clipRect(Offset.zero & size);
  SweepPainter(tracker).paint(canvas, size);
  final image = await recorder.endRecording().toImage(360, 640);
  final bytes = (await image.toByteData())!;
  image.dispose();
  var area = Rect.zero;
  for (var i = 0; i < 360 * 640; i++) {
    if (bytes.getUint8(i * 4 + 3) == 0) continue;
    final pixel = Offset((i % 360).toDouble(), (i ~/ 360).toDouble()) & const Size(1, 1);
    area = area.isEmpty ? pixel : area.expandToInclude(pixel);
  }
  return area;
}

void main() {
  test('the turn of the sensor becomes the turn of the camera', () {
    // The phone is upright and turns 90 degrees to the left around the vertical axis of the world, which is z.
    PhoneTurn read(double angle) {
      final upright = Turn.around(const Vec(math.pi / 2, 0, 0));
      final turn = Turn.around(Vec(0, 0, angle)).after(upright);
      final w = math.sqrt(1 + turn.right.x + turn.down.y + turn.ahead.z) / 2;
      return turnOfRead([
        1e15,
        (turn.ahead.y - turn.down.z) / (4 * w),
        (turn.right.z - turn.ahead.x) / (4 * w),
        (turn.down.x - turn.right.y) / (4 * w),
        w,
      ]);
    }

    final change = read(0.2).turn.after(read(0).turn.inverse);
    final ahead = change.apply(const Vec(0, 0, 1));
    // The camera turned to the left, so the scene moves to the right.
    expect(ahead.x, closeTo(math.sin(0.2), 1e-6));
    expect(ahead.y, closeTo(0, 1e-6));
    expect(read(0).at, DateTime.fromMicrosecondsSinceEpoch(1000000000000000));
  });

  test('the focal length has a default if the platform does not give it', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    expect(await focalOfCamera(), defaultFocal);
  });

  testWidgets('the panel shows each code with its number, and opens it', (tester) async {
    final tracker = _trackerWith(['4006381333931', '5012345678900']);
    addTearDown(tracker.dispose);
    final opened = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [SweepPanel(tracker: tracker, onOpen: (code) => opened.add(code.text))],
        ),
      ),
    );
    expect(find.text('Found · 2'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    await tester.tap(find.text('4006381333931'));
    expect(opened, ['4006381333931']);

    tracker.clear();
    await tester.pump();
    expect(find.text('Found · 0'), findsOneWidget);
  });

  testWidgets('the overlay draws a box in the view, and a dot at the side for a code outside', (tester) async {
    final tracker = _trackerWith(['4006381333931']);
    addTearDown(tracker.dispose);
    // The code is above the center of the picture, near its left side.
    final before = (await tester.runAsync(() => _drawnArea(tracker)))!;
    expect(before.width, greaterThan(40));

    // The phone turns to the right by a large angle, so the code is outside on the left.
    tracker
      ..addTurn(Turn.none, at: DateTime(2026))
      ..clear()
      ..addFrame(emptyFrame(width: 640, height: 360), lens: _lens, at: DateTime(2026))
      ..addFound([_codeAt(0, '4006381333931')], at: DateTime(2026))
      ..addTurn(Turn.around(const Vec(0, -1, 0)), at: DateTime(2026, 1, 1, 0, 0, 1))
      ..addFrame(emptyFrame(width: 640, height: 360), lens: _lens, at: DateTime(2026, 1, 1, 0, 0, 1));
    final after = (await tester.runAsync(() => _drawnArea(tracker)))!;
    expect(after.width, lessThan(25));
    expect(after.left, lessThan(20));
  });

  testWidgets('the first screen opens the sweep, and it stops when the user goes back', (tester) async {
    final controller = ScanController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(home: ScannerPage(controller: controller)));
    await tester.tap(find.byTooltip('Sweep over many codes'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Found · 0'), findsOneWidget);
    await tester.tap(find.byTooltip('Start again'));
    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Found · 0'), findsNothing);
  });
}
