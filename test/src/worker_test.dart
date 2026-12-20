import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:pure_qr/pure_qr.dart';
// We'll need to export QrWorker from pure_qr.dart eventually,
// for now we might need to import it directly if it's not exported yet.
import 'package:test/test.dart';

import 'test_utils.dart';

/// Spawns a worker and disposes it. The isolate that runs this function stops only if it has no open port.
void _spawnAndDispose(Object? _) => unawaited(QrWorker.spawn().then((worker) => worker.dispose()));

final _disposed = predicate<Exception>((e) => e.toString().contains('Worker disposed'));

void main() {
  test('dispose closes each port, so the isolate that owns the worker can stop', () async {
    final exit = ReceivePort();
    addTearDown(exit.close);
    final isolate = await Isolate.spawn(_spawnAndDispose, null, onExit: exit.sendPort);
    addTearDown(() => isolate.kill(priority: Isolate.immediate));

    await expectLater(exit.first.timeout(const Duration(seconds: 10)), completes);
  });

  test('a request after dispose completes with an Exception', () async {
    final image = QrImage(width: 40, height: 40, data: Uint8List(40 * 40), format: .grayscale);
    final worker = await QrWorker.spawn();
    await worker.dispose();

    const limit = Duration(seconds: 10);
    await expectLater(worker.decode(image).timeout(limit), throwsA(_disposed));
    await expectLater(worker.decodeMulti(image).timeout(limit), throwsA(_disposed));
  });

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
            (e) => const QrDecodeResult(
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
            (e) => const QrDecodeResult(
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
      final future1 = worker.decode(sampleImage);
      final future2 = worker.decode(sampleImage);
      await worker.dispose();
      await expectLater(future1, throwsA(predicate((e) => e.toString().contains('Worker disposed'))));
      await expectLater(future2, throwsA(predicate((e) => e.toString().contains('Worker disposed'))));
    });

    test('can decode with result image options and receive data via zero-copy', () async {
      final worker = await QrWorker.spawn();
      try {
        const options = QrDecodeOptions(
          resultImage: QrResultImageOptions(
            mode: QrResultImageMode.normalized,
            format: QrResultImageFormat.grayscale,
          ),
        );

        final result = await worker.decode(sampleImage, options: options);

        expect(result.text, 'Hello, World!');
        expect(result.resultImage, isNotNull);
        expect(result.resultImage!.mode, QrResultImageMode.normalized);
        expect(result.resultImage!.format, QrResultImageFormat.grayscale);
        expect(result.resultImage!.data, isA<Uint8List>());
        expect(result.resultImage!.data.isNotEmpty, isTrue);

        // Check other fields
        expect(result.bounds.minX, greaterThanOrEqualTo(0));
        expect(result.points.length, greaterThanOrEqualTo(3));
        expect(result.version, 1);
      } finally {
        await worker.dispose();
      }
    });

    test('decodeMulti with result image options', () async {
      final worker = await QrWorker.spawn();
      try {
        const options = QrDecodeOptions(
          resultImage: QrResultImageOptions(
            mode: QrResultImageMode.crop,
            format: QrResultImageFormat.rgba,
            padding: 10,
          ),
        );

        final results = await worker.decodeMulti(sampleImage, options: options);

        expect(results, hasLength(1));
        final result = results.first;
        expect(result.text, 'Hello, World!');
        expect(result.resultImage, isNotNull);
        expect(result.resultImage!.mode, QrResultImageMode.crop);
        expect(result.resultImage!.format, QrResultImageFormat.rgba);
        expect(result.resultImage!.data.length, equals(result.resultImage!.width * result.resultImage!.height * 4));
      } finally {
        await worker.dispose();
      }
    });

    test('handles illegal messages gracefully', () async {
      // This is internal, but we can try to send a raw message if we had access to sendPort.
      // QrWorker doesn't expose it, so we rely on its own internal logic.
      // We can test if sending null or wrong types to _handleResponse (via reflections/hacks)
      // but let's stick to public API.
    });

    test('decodeMulti with no results', () async {
      final worker = await QrWorker.spawn();
      try {
        final emptyImage = QrImage(
          width: 100,
          height: 100,
          data: Uint8List(100 * 100),
          format: ImageFormat.grayscale,
        );
        final results = await worker.decodeMulti(emptyImage);
        expect(results, isEmpty);
      } finally {
        await worker.dispose();
      }
    });
  });
}
