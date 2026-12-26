import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:pure_qr_example/src/engine.dart';
import 'package:pure_qr_example/src/geometry.dart';
import 'package:pure_qr_example/src/settings.dart';

import 'helpers.dart';

void main() {
  // A code of version 2 or more has an alignment pattern near its last corner, and a code of version 1 does not.
  for (final (version, text) in [(1, 'box'), (2, 'b' * 24), (7, 'b' * 120)]) {
    test('the corners of a code of version $version are at the edges of its modules', () async {
      final frame = frameWithCode(text);
      final code = (await decodeFrame(frame, const ScanSettings(useWorker: false))).results.single;
      final result = code.qr!;
      expect(result.version, version);

      final corners = code.corners;

      // The encoder adds a border of 2 modules, and one module is 4 pixels.
      final end = 8.0 + 4 * result.size;
      for (final (index, corner) in [const Offset(8, 8), Offset(end, 8), Offset(end, end), Offset(8, end)].indexed) {
        expect(corners[index].dx, closeTo(corner.dx, 3));
        expect(corners[index].dy, closeTo(corner.dy, 3));
      }
    });
  }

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
