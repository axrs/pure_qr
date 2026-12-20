import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:pure_qr/pure_qr.dart';
import 'package:test/test.dart';

import 'test_utils.dart';

/// Spawns a worker and disposes it. The isolate that runs this function stops only if it has no open port.
void _spawnAndDispose(Object? _) => unawaited(QrWorker.spawn().then((worker) => worker.dispose()));

/// Matches an [Exception] whose message contains [text].
Matcher _exceptionWith(String text) => isA<Exception>().having((error) => '$error', 'message', contains(text));

final _disposed = _exceptionWith('Worker disposed');
final _superseded = _exceptionWith('Superseded by a newer frame');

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
      final result = await worker.decode(sampleImage);

      expect(result.text, 'Hello, World!');
    });

    test('decodes all the codes', () async {
      final results = await worker.decodeMulti(imageOfCodes(['FIRST', 'SECOND']));

      expect(results.map((result) => result.text), unorderedEquals(['FIRST', 'SECOND']));
    });

    test('gives an empty list for an image with no code', () async {
      final blank = imageOf((_, _) => 0, width: 100, height: 100);

      expect(await worker.decodeMulti(blank), isEmpty);
    });

    test('replaces the image that waits with a newer image', () async {
      final first = worker.decode(sampleImage);
      final waiting = expectLater(worker.decode(sampleImage), throwsA(_superseded));
      final newest = worker.decode(sampleImage);

      await waiting;
      expect((await first).text, 'Hello, World!');
      expect((await newest).text, 'Hello, World!');
    });

    test('decodes the next image after an error', () async {
      final invalid = QrImage(width: 10, height: 10, data: Uint8List(0), format: .rgba);

      await expectLater(worker.decode(invalid), throwsException);
      expect((await worker.decode(sampleImage)).text, 'Hello, World!');
    });

    test('completes the open requests with an Exception when it stops', () async {
      final running = expectLater(worker.decode(sampleImage), throwsA(_disposed));
      final waiting = expectLater(worker.decode(sampleImage), throwsA(_disposed));

      await worker.dispose();

      await running;
      await waiting;
    });

    test('decode gives the same result as the decoder, with the image of the result', () async {
      const options = QrDecodeOptions(
        resultImage: QrResultImageOptions(mode: .normalized, format: .grayscale),
      );
      final expected = QrDecoder.decode(sampleImage, options: options);

      final result = await worker.decode(sampleImage, options: options);

      expect('$result', '$expected');
      expect(result.resultImage?.data, expected.resultImage!.data);
    });

    test('decodeMulti gives the same result as the decoder, with the image of the result', () async {
      const options = QrDecodeOptions(
        resultImage: QrResultImageOptions(mode: .crop, format: .rgba, padding: 10),
      );
      final expected = QrDecoder.decodeMulti(sampleImage, options: options);

      final results = await worker.decodeMulti(sampleImage, options: options);

      expect('$results', '$expected');
      expect(results.single.resultImage?.data, expected.single.resultImage!.data);
    });
  });
}
