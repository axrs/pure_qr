// As a benchmark, we want values explicitly declared
// ignore_for_file: avoid_print, avoid_redundant_argument_values

import 'dart:typed_data';

import 'package:benchmark_harness/benchmark_harness.dart';
import 'package:pure_qr/pure_qr.dart';

abstract class QrBenchmark extends BenchmarkBase {
  const QrBenchmark(super.name);

  // The default runs the operation 10 times, and then the time is not the time of one operation.
  @override
  void exercise() => run();

  @override
  void report() {
    final runtime = measure();
    final opsPerSec = 1000000 / runtime;
    print('$name: ${runtime.toStringAsFixed(2)} us (${opsPerSec.toStringAsFixed(2)} ops/sec)');
  }
}

class EncodeBenchmark extends QrBenchmark {
  EncodeBenchmark(String name, this.text, [this.opts]) : super('Encode $name');
  final String text;
  final QrOpts? opts;

  @override
  void run() {
    // The time includes the bitmap with a border of 2 modules, as before `encodeQR` returned a `QrSymbol`.
    encodeQR(text: text, opts: opts).valueOrNull?.toBitmap();
  }
}

class DecodeBenchmark extends QrBenchmark {
  DecodeBenchmark(String name, this.image, this.expected) : super('Decode: $name');
  final QrImage image;
  final String expected;

  @override
  void run() {
    final text = QrDecoder.decode(
      image,
      options: const QrDecodeOptions(stopAtFirst: true),
    ).valueOrNull?.firstOrNull?.text;
    if (text != expected) {
      throw StateError('Benchmark mismatch: expected $expected, got ${text ?? 'no code'}');
    }
  }
}

QrImage bitmapToQrImage(Bitmap bm) {
  final data = Uint8List(bm.width * bm.height);
  for (var y = 0; y < bm.height; y++) {
    for (var x = 0; x < bm.width; x++) {
      data[y * bm.width + x] = bm.get(x: x, y: y) ? 0 : 255;
    }
  }
  return QrImage(
    width: bm.width,
    height: bm.height,
    data: data,
    format: .grayscale,
  );
}

void main() {
  const smallText = 'HELLO WORLD';

  print('# Encoding Benchmarks');
  EncodeBenchmark('Numeric (V1, Med)', '1234567890', const QrOpts(version: 1, ecc: .medium)).report();
  EncodeBenchmark('Alphanum (V1, Med)', 'HELLO WORLD', const QrOpts(version: 1, ecc: .medium)).report();
  EncodeBenchmark('Byte (V1, Med)', 'hello world', const QrOpts(version: 1, ecc: .medium)).report();
  EncodeBenchmark('Large (V10, Med)', 'H' * 250, const QrOpts(version: 10, ecc: .medium)).report();
  EncodeBenchmark('Huge (V40, Med)', 'H' * 2000, const QrOpts(version: 40, ecc: .medium)).report();
  EncodeBenchmark(
    'Huge (V40, Med, No Mask Search)',
    'H' * 2000,
    const QrOpts(version: 40, ecc: .medium, mask: 0),
  ).report();

  print('\n# Decoding Benchmarks');
  final smallBm = _encode(
    text: smallText,
    opts: const QrOpts(version: 1, ecc: .medium),
    scale: 4,
  );
  final smallImg = bitmapToQrImage(smallBm);
  DecodeBenchmark('Small V1 (scale 4)', smallImg, 'HELLO WORLD').report();

  final midBm = _encode(
    text: 'H' * 250,
    opts: const QrOpts(version: 10, ecc: .medium),
    scale: 2,
  );
  final midImg = bitmapToQrImage(midBm);
  DecodeBenchmark('Mid V10 (scale 2)', midImg, 'H' * 250).report();

  final largeBm = _encode(
    text: 'H' * 1000,
    opts: const QrOpts(version: 40, ecc: .medium),
  );
  final largeImg = bitmapToQrImage(largeBm);
  DecodeBenchmark('Huge V40 (scale 1)', largeImg, 'H' * 1000).report();
}

/// Returns the code of [text]. Stops the benchmark if the encoder fails.
Bitmap _encode({required String text, QrOpts? opts, int scale = 1}) => switch (encodeQR(text: text, opts: opts)) {
  QrSuccess(:final value) => value.toBitmap(scale: scale),
  final QrFailure<QrSymbol> failure => throw StateError('$failure'),
};
