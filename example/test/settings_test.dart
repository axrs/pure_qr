import 'package:camera/camera.dart' show ResolutionPreset;
import 'package:flutter_test/flutter_test.dart';
import 'package:pure_qr/pure_qr.dart' hide Point, Size;
import 'package:pure_qr_example/src/settings.dart';

void main() {
  test('the settings give the options of the decoder', () {
    const settings = ScanSettings(uniqueOnly: false, stopAtFirst: true, imageMode: QrResultImageMode.modules);

    final options = settings.options;

    expect(options.uniqueOnly, isFalse);
    expect(options.stopAtFirst, isTrue);
    expect(options.resultImage.mode, QrResultImageMode.modules);
    expect(options.resultImage.format, QrResultImageFormat.grayscale);
    expect(options.resultImage.validate, returnsNormally);
  });

  test('each image mode is valid with the grayscale format', () {
    for (final mode in QrResultImageMode.values) {
      expect(ScanSettings(imageMode: mode).options.resultImage.validate, returnsNormally, reason: mode.name);
    }
  });

  test('the label names the settings', () {
    expect(const ScanSettings().label, 'Multi · unique · worker · 720p');
    expect(
      const ScanSettings(multi: false, useWorker: false, resolution: ResolutionPreset.veryHigh).label,
      'Single · main isolate · 1080p',
    );
  });

  test('the shortest gap between two decodes follows the limit of frames', () {
    expect(const ScanSettings(maxFramesPerSecond: 10).minGap, const Duration(milliseconds: 100));
  });

  test('a copy with one change is not equal, and a copy with no change is equal', () {
    const settings = ScanSettings();

    expect(settings.copyWith(), settings);
    expect(settings.copyWith(stopAtFirst: true), isNot(settings));
  });
}
