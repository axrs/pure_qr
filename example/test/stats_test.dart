import 'package:flutter_test/flutter_test.dart';
import 'package:pure_qr_example/src/stats.dart';

void main() {
  final start = DateTime(2026, 12, 21, 8);

  ScanStats statsOf(List<double> decodeMs, {int codes = 2}) {
    final stats = ScanStats();
    for (final (i, ms) in decodeMs.indexed) {
      stats.add((at: start.add(Duration(milliseconds: 100 * i)), copyMs: 1, decodeMs: ms, codes: codes));
    }
    return stats;
  }

  test('the percentiles come from the sorted times', () {
    final stats = statsOf([30, 10, 20, 40, 100]);

    expect(stats.medianMs, 30);
    expect(stats.p95Ms, 100);
    expect(stats.decodeMs, 40);
    expect(stats.codesPerFrame, 2);
  });

  test('no frame gives no value', () {
    final stats = ScanStats();

    expect(stats.medianMs, isNull);
    expect(stats.codesPerFrame, isNull);
    expect(stats.framesPerSecond(start), 0);
  });

  test('the frames of the last 2 seconds give the frames per second', () {
    final stats = statsOf(List.filled(30, 10));

    // The frames come every 100 ms, so 20 of them are in the last 2 seconds.
    expect(stats.framesPerSecond(start.add(const Duration(milliseconds: 2950))), 10);
  });

  test('the statistics keep the last 120 frames', () {
    final stats = statsOf([for (var i = 0; i < 130; i++) i.toDouble()]);

    expect(stats.frames, hasLength(120));
    expect(stats.frames.first.decodeMs, 10);
    expect(stats.recentDecodeMs(3), [127, 128, 129]);
  });

  test('a saved run stays after a reset', () {
    final stats = statsOf([10, 20, 30])..saveRun('All codes · worker');

    stats.reset();

    expect(stats.saved.single, (label: 'All codes · worker', medianMs: 20.0, codesPerFrame: 2.0));
    expect(stats.medianMs, isNull);
  });
}
