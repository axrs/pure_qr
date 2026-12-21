import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:pure_qr/pure_qr.dart';
import 'package:test/test.dart';

import 'test_utils.dart';

/// Spawns a worker and disposes it. The isolate that runs this function stops only if it has no open port.
void _spawnAndDispose(Object? _) => unawaited(QrWorker.spawn().then((worker) => worker.dispose()));

/// Matches a failure of a decode because of [reason].
Matcher _failure(QrFailureReason reason) =>
    isA<QrFailure<List<QrDecodeResult>>>().having((failure) => failure.reason, 'reason', reason);

/// Returns the text of the first code of a decode in the worker.
Future<String> _firstText(Future<QrResult<List<QrDecodeResult>>> result) async => successOf(await result).first.text;

void main() {
  test('dispose closes each port, so the isolate that owns the worker can stop', () async {
    final exit = ReceivePort();
    addTearDown(exit.close);
    final isolate = await Isolate.spawn(_spawnAndDispose, null, onExit: exit.sendPort);
    addTearDown(() => isolate.kill(priority: Isolate.immediate));

    await expectLater(exit.first.timeout(const Duration(seconds: 10)), completes);
  });

  test('a request after dispose completes with a failure', () async {
    final image = QrImage(width: 40, height: 40, data: Uint8List(40 * 40), format: .grayscale);
    final worker = await QrWorker.spawn();
    await worker.dispose();

    expect(await worker.decode(image).timeout(const Duration(seconds: 10)), _failure(.workerDisposed));
  });

  group('a worker', () {
    late QrImage sampleImage;
    late QrWorker worker;

    setUpAll(() {
      final file = File('yomu/fixtures/qr_images/byte_lowercase.png');
      if (!file.existsSync()) throw Exception('Sample image not found');
      sampleImage = readPNG(file.path);
    });

    setUp(() async => worker = await QrWorker.spawn());
    tearDown(() => worker.dispose());

    test('decodes one code', () async {
      expect(await _firstText(worker.decode(sampleImage)), 'Hello, World!');
    });

    test('decodes all the codes', () async {
      final results = successOf(await worker.decode(imageOfCodes(['FIRST', 'SECOND'])));

      expect(results.map((result) => result.text), unorderedEquals(['FIRST', 'SECOND']));
    });

    test('gives an empty list for an image with no code', () async {
      final blank = imageOf((_, _) => 0, width: 100, height: 100);

      expect(successOf(await worker.decode(blank)), isEmpty);
    });

    test('replaces the image that waits with a newer image', () async {
      final first = worker.decode(sampleImage);
      final waiting = worker.decode(sampleImage);
      final newest = worker.decode(sampleImage);

      expect(await waiting, _failure(.superseded));
      expect(await _firstText(first), 'Hello, World!');
      expect(await _firstText(newest), 'Hello, World!');
    });

    test('gives the failure of the decoder, and then decodes the next image', () async {
      final invalid = QrImage(width: 10, height: 10, data: Uint8List(0), format: .rgba);

      expect(await worker.decode(invalid), _failure(.invalidImage));
      expect(await _firstText(worker.decode(sampleImage)), 'Hello, World!');
    });

    test('completes the open requests with a failure when it stops', () async {
      final running = worker.decode(sampleImage);
      final waiting = worker.decode(sampleImage);

      await worker.dispose();

      expect(await running, _failure(.workerDisposed));
      expect(await waiting, _failure(.workerDisposed));
    });

    test('decode gives the same result as the decoder, with the image of the result', () async {
      const options = QrDecodeOptions(
        resultImage: QrResultImageOptions(mode: .crop, format: .rgba, padding: 10),
      );
      final expected = decodeAll(sampleImage, options: options);

      final results = successOf(await worker.decode(sampleImage, options: options));

      expect('$results', '$expected');
      expect(results.single.resultImage?.data, expected.single.resultImage!.data);
    });
  });
}
