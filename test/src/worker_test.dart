import 'dart:io';
import 'dart:typed_data';
import 'package:pure_qr/pure_qr.dart';
// We'll need to export QrWorker from pure_qr.dart eventually,
// for now we might need to import it directly if it's not exported yet.
import 'package:test/test.dart';
import 'test_utils.dart';

void main() {
  group('QrWorker', () {
    late QrImage sampleImage;

    setUpAll(() {
      final file = File('yomu/fixtures/qr_images/byte_lowercase.png');
      if (!file.existsSync()) {
        throw Exception('Sample image not found');
      }
      sampleImage = readPNG(file.path);
    });

    test('can decode an image', () async {
      final worker = await QrWorker.spawn();
      try {
        final result = await worker.decode(sampleImage);
        expect(result.text, 'Hello, World!');
      } finally {
        await worker.dispose();
      }
    });

    test('can decode multiple images', () async {
      final worker = await QrWorker.spawn();
      try {
        final results = await worker.decodeMulti(sampleImage);
        expect(results, hasLength(1));
        expect(results.first.text, 'Hello, World!');
      } finally {
        await worker.dispose();
      }
    });

    test('latest frame wins backpressure', () async {
      final worker = await QrWorker.spawn();
      try {
        // Send multiple decodes quickly.
        // We expect some to be dropped if they are sent faster than the worker can process.
        // However, standard backpressure in this context often means if we are already processing one,
        // and we receive more, we only keep the latest one to process next.

        // This is tricky to test deterministically without some artificial delay in the worker.
        // But we can at least verify that it handles multiple requests.

        final future1 = worker.decode(sampleImage);
        final future2 = worker.decode(sampleImage);
        final future3 = worker.decode(sampleImage);

        final results = await Future.wait([
          future1.catchError(
            (e) => QrDecodeResult(
              text: 'superseded',
              bounds: QrBounds(minX: 0, minY: 0, maxX: 0, maxY: 0),
              points: [],
              version: 1,
              size: 21,
              ecc: ErrorCorrection.low,
              mask: 0,
              moduleSize: 1,
            ),
          ),
          future2.catchError(
            (e) => QrDecodeResult(
              text: 'superseded',
              bounds: QrBounds(minX: 0, minY: 0, maxX: 0, maxY: 0),
              points: [],
              version: 1,
              size: 21,
              ecc: ErrorCorrection.low,
              mask: 0,
              moduleSize: 1,
            ),
          ),
          future3,
        ]);

        // At least one should succeed (the last one)
        expect(results.last.text, 'Hello, World!');
      } finally {
        await worker.dispose();
      }
    });

    test('handles exceptions without dying', () async {
      final worker = await QrWorker.spawn();
      try {
        // Create an invalid image that might cause an exception
        final invalidImage = QrImage(
          width: 10,
          height: 10,
          data: Uint8List(0), // Too small data
          format: ImageFormat.rgba,
        );

        await expectLater(worker.decode(invalidImage), throwsException);

        // Isolate should still be alive
        final result = await worker.decode(sampleImage);
        expect(result.text, 'Hello, World!');
      } finally {
        await worker.dispose();
      }
    });

    test('completes pending requests with error on dispose', () async {
      final worker = await QrWorker.spawn();
      final future = worker.decode(sampleImage);
      await worker.dispose();
      await expectLater(future, throwsA(predicate((e) => e.toString().contains('Worker disposed'))));
    });
  });
}
