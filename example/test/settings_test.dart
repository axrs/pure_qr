import 'package:camera/camera.dart' show ResolutionPreset;
import 'package:flutter_test/flutter_test.dart';
import 'package:pure_qr/pure_qr.dart';
import 'package:pure_qr_example/src/code_type.dart';
import 'package:pure_qr_example/src/settings.dart';

void main() {
  test('the settings give the options of the decoder', () {
    const settings = ScanSettings(uniqueOnly: false, stopAtFirst: true, imageMode: QrResultImageMode.modules);

    final options = settings.options;

    expect(options.uniqueOnly, isFalse);
    expect(options.stopAtFirst, isTrue);
    expect(options.resultImage.mode, QrResultImageMode.modules);
    expect(options.resultImage.format, QrResultImageFormat.grayscale);
    expect(options.resultImage.problem, isNull);
  });

  test('each image mode is valid with the grayscale format', () {
    for (final mode in QrResultImageMode.values) {
      expect(ScanSettings(imageMode: mode).options.resultImage.problem, isNull, reason: mode.name);
    }
  });

  test('the label names the settings', () {
    expect(const ScanSettings().label, 'All codes · unique · worker · video · 720p');
    expect(
      const ScanSettings(
        stopAtFirst: true,
        useWorker: false,
        isVideo: false,
        resolution: ResolutionPreset.veryHigh,
      ).label,
      'First code · main isolate · 1080p',
    );
  });

  test('the label starts with the kinds of code if they are not only the QR code', () {
    expect(const ScanSettings(types: {CodeType.ean13}).label, 'EAN-13 · All codes · unique · worker · video · 720p');
    expect(const ScanSettings(types: {CodeType.qr, CodeType.ean13}).typesLabel, '2 kinds');
    expect(const ScanSettings(types: {}).typesLabel, 'No kinds');
  });

  test('the video mode is a part of the settings', () {
    const settings = ScanSettings();
    final other = settings.copyWith(isVideo: false);
    expect(settings.isVideo, isTrue);
    expect(other.isVideo, isFalse);
    expect(other, isNot(settings));
    expect(other.copyWith(useWorker: false).isVideo, isFalse);
  });

  test('the order of the kinds has no effect', () {
    const settings = ScanSettings(types: {CodeType.qr, CodeType.ean13});
    const other = ScanSettings(types: {CodeType.ean13, CodeType.qr});
    expect(settings, other);
    expect(settings.hashCode, other.hashCode);
    expect(settings, isNot(const ScanSettings()));
  });

  test('the shortest gap between two decodes follows the limit of frames', () {
    expect(const ScanSettings(maxFramesPerSecond: 10).minGap, const Duration(milliseconds: 100));
  });

  test('the default frame rate is auto, which has no gap between two decodes', () {
    const settings = ScanSettings();

    expect(settings.isAutoFramesPerSecond, isTrue);
    expect(settings.minGap, Duration.zero);
    expect(const ScanSettings(maxFramesPerSecond: 15).isAutoFramesPerSecond, isFalse);
  });

  test('a copy with one change is not equal, and a copy with no change is equal', () {
    const settings = ScanSettings();

    expect(settings.copyWith(), settings);
    expect(settings.copyWith(stopAtFirst: true), isNot(settings));
  });
}
