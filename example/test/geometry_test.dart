import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:pure_qr_example/src/engine.dart';
import 'package:pure_qr_example/src/geometry.dart';
import 'package:pure_qr_example/src/settings.dart';

import 'helpers.dart';

void main() {
  test('the corners of a code are at the edges of its modules', () async {
    // A code of version 1 has 21 modules. The encoder adds a border of 2 modules, and one module is 4 pixels.
    final frame = frameWithCode('box');
    final result = (await decodeFrame(frame, const ScanSettings(useWorker: false))).results.single;

    final corners = cornersOf(result.qr!);

    const near = 3.0;
    expect(corners[0].dx, closeTo(8, near));
    expect(corners[0].dy, closeTo(8, near));
    expect(corners[1].dx, closeTo(92, near));
    expect(corners[2].dx, closeTo(92, near));
    expect(corners[2].dy, closeTo(92, near));
    expect(corners[3].dy, closeTo(92, near));
  });

  test('a frame of the sensor turns by 90 degrees to the preview', () {
    const transform = FrameToPreview(frameSize: Size(1280, 720), rotation: 90, previewSize: Size(360, 640));

    expect(transform.uprightSize, const Size(720, 1280));
    expect(transform.map(Offset.zero), const Offset(360, 0));
    expect(transform.map(const Offset(1280, 720)), const Offset(0, 640));
  });

  test('a frame with no rotation only scales', () {
    const transform = FrameToPreview(frameSize: Size(200, 100), rotation: 0, previewSize: Size(400, 200));

    expect(transform.map(const Offset(50, 25)), const Offset(100, 50));
  });

  test('a frame turns by 270 degrees for a front camera', () {
    const transform = FrameToPreview(frameSize: Size(200, 100), rotation: 270, previewSize: Size(100, 200));

    expect(transform.map(Offset.zero), const Offset(0, 200));
  });
}
