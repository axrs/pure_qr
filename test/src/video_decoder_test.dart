import 'dart:typed_data';

import 'package:pure_qr/pure_qr.dart';
import 'package:pure_qr/src/video_tiles.dart';
import 'package:test/test.dart';

const _width = 1280;
const _height = 720;

/// Draws a code with its first module at ([left], [top]) in a frame of a camera.
QrImage _frameOf({
  int left = 900,
  int top = 420,
  int scale = 5,
  int light = 200,
  int dark = 40,
  String text = 'video',
}) {
  final modules = encodeQR(text: text).valueOrNull!.toBitmap(border: 0);
  final data = Uint8List(_width * _height)..fillRange(0, _width * _height, light);
  for (var y = 0; y < modules.height * scale; y++) {
    for (var x = 0; x < modules.width * scale; x++) {
      if (modules.get(x: x ~/ scale, y: y ~/ scale)) data[(top + y) * _width + left + x] = dark;
    }
  }
  return QrImage(width: _width, height: _height, data: data, format: .grayscale);
}

/// Returns the results of each of the first [count] frames of a video that shows only [frame].
List<List<QrDecodeResult>> _decodeAll(QrImage frame, {int count = 8, QrVideoDecoder? decoder}) {
  final video = decoder ?? QrVideoDecoder();
  return [for (var i = 0; i < count; i++) video.decode(frame).valueOrNull!];
}

void main() {
  test('reads a usual code in each frame', () {
    for (final results in _decodeAll(_frameOf())) {
      expect(results.single.text, 'video');
    }
  });

  test('reads a usual code also when there is no time', () {
    for (final results in _decodeAll(_frameOf(), decoder: QrVideoDecoder(frameBudget: Duration.zero))) {
      expect(results.single.text, 'video');
    }
  });

  test('reads a code with a covered corner in some of the frames, also when there is no time', () {
    final frame = _frameOf();
    final code = encodeQR(text: 'video').valueOrNull!.toBitmap(border: 0);
    // The finder pattern at the top right becomes light.
    for (var y = 420; y < 420 + 8 * 5; y++) {
      final end = y * _width + 900 + code.width * 5;
      frame.data.fillRange(end - 8 * 5, end, 200);
    }

    final found = _decodeAll(frame, count: 24, decoder: QrVideoDecoder(frameBudget: Duration.zero));

    expect(found.expand((results) => results).map((result) => result.text), contains('video'));
  });

  test('reads a negative code in some of the frames', () {
    final results = _decodeAll(_frameOf(light: 40, dark: 200)).expand((results) => results);
    expect(results.map((result) => result.text), contains('video'));
  });

  test('gives the position of a pale code in the full frame', () {
    final frame = _frameOf(scale: 3, dark: 192);
    // The tiles for pale codes are the first ones.
    final found = _decodeAll(frame, count: 12, decoder: QrVideoDecoder(frameBudget: const Duration(minutes: 1)));
    final result = found.expand((results) => results).first;
    expect(result.text, 'video');
    expect(result.bounds.minX, closeTo(900, 9));
    expect(result.bounds.minY, closeTo(420, 9));
  });

  test('stops at the first code', () {
    final result = QrVideoDecoder().decode(_frameOf(), options: const QrDecodeOptions(stopAtFirst: true));
    expect(result.valueOrNull!.single.text, 'video');
  });

  test('fails for a frame that is too small', () {
    final frame = QrImage(width: 8, height: 8, data: Uint8List(64), format: .grayscale);
    expect(QrVideoDecoder().decode(frame), isA<QrFailure<List<QrDecodeResult>>>());
  });

  test('has each pixel in a tile of each search', () {
    for (final (width, height) in [(1920, 1080), (720, 480), (100, 60), (545, 769)]) {
      // An image with no contrast has no slow variants.
      final data = Uint8List.fromList([for (var i = 0; i < width * height; i++) i % 3 * 100]);
      final gray = QrImage(width: width, height: height, data: data, format: .grayscale);
      final areas = <({int x, int y, int right, int bottom})>{};
      for (var turn = 0; turn < tileCountOf(width, height); turn++) {
        for (final (:origin, gray: (:image, scale: _), bitmap: _, scale: _, hasNoise: _, minModuleSize: _)
            in tileVariantsOf(
              gray,
              turn: turn,
            )) {
          areas.add((x: origin.x, y: origin.y, right: origin.x + image.width, bottom: origin.y + image.height));
        }
      }
      for (final x in [0, width ~/ 3, width ~/ 2, width - 1]) {
        for (final y in [0, height ~/ 3, height ~/ 2, height - 1]) {
          expect(areas.any((area) => x >= area.x && y >= area.y && x < area.right && y < area.bottom), isTrue);
        }
      }
    }
  });

  test('decodes the frames of a video in a worker', () async {
    final worker = await QrWorker.spawn();
    addTearDown(worker.dispose);
    final result = await worker.decodeFrame(_frameOf());
    expect(result.valueOrNull!.single.text, 'video');
  });
}
