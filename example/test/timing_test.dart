import 'package:camera/camera.dart' show ResolutionPreset;
import 'package:flutter_test/flutter_test.dart';
import 'package:pure_qr/pure_qr.dart';
import 'package:pure_qr_example/src/timing.dart';

void main() {
  test('each test image has the size of its resolution, and the decoder reads its code', () {
    for (final MapEntry(key: resolution, value: (:width, :height)) in frameSizes.entries) {
      if (resolution == ResolutionPreset.max) continue;
      final image = testImageOf(width: width, height: height);

      expect((image.width, image.height), (width, height));
      expect(QrDecoder.decode(image).valueOrNull?.map((code) => code.text), [testText], reason: resolution.name);
    }
  });

  test('the median decode time is more than zero', () {
    final image = testImageOf(width: 720, height: 480);

    expect(medianDecodeTime(image, const QrDecodeOptions(), rounds: 3), greaterThan(Duration.zero));
  });

  test('the measurement runs in another isolate and gives a time', () async {
    final time = await measureDecodeTime(ResolutionPreset.medium, const QrDecodeOptions(stopAtFirst: true));

    expect(time, greaterThan(Duration.zero));
  });

  test('the frame rate is the number of decodes in one second, from 1 to the limit of the camera', () {
    expect(framesPerSecondFor(const Duration(milliseconds: 40)), 25);
    expect(framesPerSecondFor(const Duration(milliseconds: 1)), maxCameraFramesPerSecond);
    expect(framesPerSecondFor(const Duration(seconds: 2)), 1);
    expect(framesPerSecondFor(Duration.zero), maxCameraFramesPerSecond);
  });
}
