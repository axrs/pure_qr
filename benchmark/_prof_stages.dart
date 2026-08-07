// Stage profiling for decode pipeline.
import 'dart:typed_data';
import 'package:dart_pmqr/dart_pmqr.dart';
import 'package:dart_pmqr/src/decoder.dart';
import 'package:dart_pmqr/src/bitmap.dart';
import 'package:dart_pmqr/src/painter.dart';
import 'package:dart_pmqr/src/info.dart';

QrImage bitmapToQrImage(Bitmap bm) {
  final data = Uint8List(bm.width * bm.height);
  for (var y = 0; y < bm.height; y++) {
    for (var x = 0; x < bm.width; x++) {
      data[y * bm.width + x] = bm.get(x: x, y: y) ? 0 : 255;
    }
  }
  return QrImage(width: bm.width, height: bm.height, data: data, format: ImageFormat.grayscale);
}

void main() {
  final largeBm = encodeQR(
    text: 'H' * 1000,
    opts: QrOpts(version: 40, ecc: ErrorCorrection.medium, scale: 1),
  );
  final img = bitmapToQrImage(largeBm);
  // warmup
  for (var i = 0; i < 3; i++) {
    QrDecoder.decode(img);
  }
  const n = 20;
  final sw = Stopwatch()..start();
  late Bitmap bmp;
  for (var i = 0; i < n; i++) {
    bmp = Binarizer.toBitmap(img);
  }
  print('binarize: ${sw.elapsedMicroseconds / n} us');
  sw.reset();
  late dynamic detected;
  for (var i = 0; i < n; i++) {
    detected = Detector.detect(bmp);
  }
  print('detect: ${sw.elapsedMicroseconds / n} us');
  sw.reset();
  for (var i = 0; i < n; i++) {
    QrDecoder.decodeBitmap(detected.bits as Bitmap);
  }
  print('decodeBitmap: ${sw.elapsedMicroseconds / n} us');

  final bits = detected.bits as Bitmap;
  sw.reset();
  late dynamic info;
  for (var i = 0; i < n; i++) {
    info = Detector.parseInfo(bits);
  }
  print('  parseInfo: ${sw.elapsedMicroseconds / n} us');
  sw.reset();
  late Bitmap tpl;
  for (var i = 0; i < n; i++) {
    tpl = drawTemplate(
      version: info.version as int,
      ecc: info.ecc as ErrorCorrection,
      maskIdx: info.mask as int,
      test: true,
    );
  }
  print('  drawTemplate: ${sw.elapsedMicroseconds / n} us');
  sw.reset();
  var acc = 0;
  for (var i = 0; i < n; i++) {
    zigzag(
      tpl: tpl,
      maskIdx: info.mask as int,
      fn: (x, y, m) {
        acc += m ? 1 : 0;
      },
    );
  }
  print('  zigzag(noop): ${sw.elapsedMicroseconds / n} us ($acc)');
}
