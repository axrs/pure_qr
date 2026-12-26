import 'package:flutter_test/flutter_test.dart';
import 'package:pure_qr/pure_qr.dart';
import 'package:pure_qr_example/src/engine.dart';
import 'package:pure_qr_example/src/frame.dart';
import 'package:pure_qr_example/src/settings.dart';

import 'helpers.dart';

void main() {
  test('the brightness plane becomes a grayscale image with the stride of the camera', () {
    final frame = frameWithCode('stride', padding: 16);

    final image = lumaImageOf(frame);

    expect(image.format, ImageFormat.grayscale);
    expect(image.bytesPerRow, frame.width + 16);
    expect(image.data, same(frame.bytes));
  });

  test('a copy of the plane has other bytes, so the camera can use its buffer again', () {
    final frame = frameWithCode('copy');

    final image = lumaImageOf(frame, copy: true);

    expect(image.data, isNot(same(frame.bytes)));
    expect(image.data, frame.bytes);
  });

  test('decode reads a code from a frame with padding at the end of each row', () async {
    final frame = frameWithCode('https://pub.dev/packages/pure_qr', padding: 24);

    final (:results, copy: _, :decode) = await decodeFrame(frame, const ScanSettings(useWorker: false));

    expect(results.map((result) => result.text), ['https://pub.dev/packages/pure_qr']);
    expect(results.single.qr?.resultImage?.mode, QrResultImageMode.normalized);
    expect(decode, greaterThan(Duration.zero));
  });

  test('decode reads a code with and without the video mode', () async {
    final frame = frameWithCode('mode');
    final worker = await QrWorker.spawn();
    addTearDown(worker.dispose);
    for (final isVideo in [true, false]) {
      for (final used in [worker, null]) {
        final settings = ScanSettings(isVideo: isVideo, useWorker: used != null);
        final (:results, copy: _, decode: _) = await decodeFrame(frame, settings, worker: used);
        expect(results.single.text, 'mode');
      }
    }
  });

  test('decode with no code in the frame gives no result', () async {
    final (:results, copy: _, decode: _) = await decodeFrame(
      emptyFrame(),
      const ScanSettings(stopAtFirst: true, useWorker: false),
    );

    expect(results, isEmpty);
  });

  test('a worker reads the code of a frame', () async {
    final worker = await QrWorker.spawn();
    addTearDown(worker.dispose);

    final (:results, copy: _, decode: _) = await decodeFrame(
      frameWithCode('worker'),
      const ScanSettings(),
      worker: worker,
    );

    expect(results.single.text, 'worker');
  });
}
