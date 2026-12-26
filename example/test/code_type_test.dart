import 'package:flutter_test/flutter_test.dart';
import 'package:pure_codes/pure_codes.dart' as codes;
import 'package:pure_qr/pure_qr.dart';
import 'package:pure_qr_example/src/code_type.dart';
import 'package:pure_qr_example/src/engine.dart';
import 'package:pure_qr_example/src/plain_code.dart';
import 'package:pure_qr_example/src/settings.dart';

void main() {
  test('the app has each kind of code of the two packages', () {
    expect({for (final type in CodeType.values) ?type.format}, {...codes.CodeFormat.all, codes.CodeFormat.pharmacode});
    expect(CodeType.of(CodeGroup.qr), hasLength(1 + CompactQrFormat.values.length));
  });

  group('the app creates and scans', () {
    for (final type in CodeType.values) {
      test(type.label, () async {
        final code = encodePlain(type, type.sample);
        expect(code.error, isNull);
        expect(code.svg, startsWith('<svg'));

        final settings = ScanSettings(types: {type}, useWorker: false);
        final (:results, copy: _, decode: _) = await decodeFrame(code.image!, settings);

        expect([for (final result in results) (result.type, result.text)], [(type, type.sample)]);
        expect(results.single.corners, hasLength(4));
      });
    }
  });

  test('a barcode with its text below the bars is higher, and the app scans it', () async {
    final plain = encodePlain(CodeType.ean13, CodeType.ean13.sample);
    final code = encodePlain(CodeType.ean13, CodeType.ean13.sample, showText: true);
    expect(code.image!.height / code.image!.width, greaterThan(plain.image!.height / plain.image!.width));

    final settings = ScanSettings(types: CodeType.of(CodeGroup.barcode).toSet(), useWorker: false);
    final (:results, copy: _, decode: _) = await decodeFrame(code.image!, settings);

    expect(results.map((result) => result.text), [CodeType.ean13.sample]);
  });

  test('the app does not read a kind that is not in the settings', () async {
    final image = encodePlain(CodeType.ean13, CodeType.ean13.sample).image!;
    for (final types in [
      {CodeType.qr},
      {CodeType.aztec, CodeType.microQr},
      <CodeType>{},
    ]) {
      final (:results, copy: _, decode: _) = await decodeFrame(image, ScanSettings(types: types, useWorker: false));
      expect(results, isEmpty);
    }
  });

  test('a text that the kind cannot hold gives an error', () {
    for (final (type, text) in [
      (CodeType.ean13, 'abc'),
      (CodeType.pharmacode, '2'),
      (CodeType.aruco4x4, 'seven'),
      (CodeType.aruco4x4, '50'),
      (CodeType.qr, 'x' * 8000),
    ]) {
      final code = encodePlain(type, text);
      expect(code.error, isNotEmpty, reason: type.label);
      expect(code.image, isNull);
    }
  });

  test('a worker and a second isolate read the QR code and the other kinds', () async {
    final worker = await QrWorker.spawn();
    addTearDown(worker.dispose);
    const settings = ScanSettings(types: {CodeType.qr, CodeType.dataMatrix});
    for (final type in settings.types) {
      final (:results, copy: _, decode: _) = await decodeFrame(
        encodePlain(type, type.sample).image!,
        settings,
        worker: worker,
      );
      expect(results.single.type, type);
    }
  });
}
