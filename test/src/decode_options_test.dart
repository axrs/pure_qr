import 'package:pure_qr/pure_qr.dart';
import 'package:test/test.dart';

import 'test_utils.dart';

void main() {
  final image = imageOfCodes(['SAME', 'SAME', 'OTHER']);

  List<String> textsOf(List<QrDecodeResult> results) => [for (final result in results) result.text];

  test('decodeMulti returns each text one time by default', () {
    expect(textsOf(decodeAll(image)), unorderedEquals(['SAME', 'OTHER']));
  });

  test('decodeMulti returns codes with the same text if uniqueOnly is false', () {
    final results = decodeAll(image, options: const QrDecodeOptions(uniqueOnly: false));

    expect(textsOf(results), unorderedEquals(['SAME', 'SAME', 'OTHER']));
  });

  test('decodeMulti returns one code if stopAtFirst is true', () {
    const options = QrDecodeOptions(stopAtFirst: true, uniqueOnly: false);

    expect(decodeAll(image, options: options), hasLength(1));
  });

  test('QrWorker gives the options to the decoder', () async {
    final worker = await QrWorker.spawn();
    addTearDown(worker.dispose);

    final all = successOf(await worker.decode(image, options: const QrDecodeOptions(uniqueOnly: false)));
    final first = successOf(await worker.decode(image, options: const QrDecodeOptions(stopAtFirst: true)));

    expect(all, hasLength(3));
    expect(first, hasLength(1));
  });
}
