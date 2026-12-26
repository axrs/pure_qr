import 'package:flutter_test/flutter_test.dart';
import 'package:pure_qr_example/src/captured.dart';
import 'package:pure_qr_example/src/engine.dart';
import 'package:pure_qr_example/src/found_code.dart';
import 'package:pure_qr_example/src/settings.dart';

import 'helpers.dart';

Future<FoundCode> resultOf(String text) async =>
    (await decodeFrame(frameWithCode(text), const ScanSettings(useWorker: false))).results.single;

void main() {
  test('the store keeps one code for each text and counts the frames', () async {
    final first = await resultOf('first');
    final second = await resultOf('second');
    final store = CaptureStore();
    final start = DateTime(2026, 12, 21, 8);

    store
      ..addAll([first, second], at: start, decodeMs: 30)
      ..addAll([first, first], at: start.add(const Duration(seconds: 1)), decodeMs: 20);

    expect(store.length, 2);
    expect(store.codes.first.text, 'first');
    expect(store[first.key]?.reads, 2);
    expect(store[first.key]?.firstSeen, start);
    expect(store[first.key]?.decodeMs, 20);
    expect(store[second.key]?.reads, 1);
  });

  test('a clear removes the codes', () async {
    final store = CaptureStore()..addAll([await resultOf('gone')], at: DateTime(2026), decodeMs: 1);

    store.clear();

    expect(store.codes, isEmpty);
  });

  test('the kind of a text comes from its start', () {
    expect(kindOf('https://example.com'), CodeKind.link);
    expect(kindOf('HTTP://EXAMPLE.COM'), CodeKind.link);
    expect(kindOf('WIFI:T:WPA;S:Studio;P:secret;;'), CodeKind.wifi);
    expect(kindOf('SKU-20491-B'), CodeKind.text);
  });
}
