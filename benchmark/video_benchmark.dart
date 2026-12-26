// The output of a benchmark goes to the terminal.
// ignore_for_file: avoid_print
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_qr/pure_qr.dart';

/// The frame sizes of the benchmark, with their names.
const _sizes = [
  (name: '480p', width: 720, height: 480),
  (name: '720p', width: 1280, height: 720),
  (name: '1080p', width: 1920, height: 1080),
  (name: '12 MP', width: 4000, height: 3000),
];

/// The number of codes in the frames of the benchmark.
const _codeCounts = [0, 1, 4];

/// The number of decodes of each frame. The report gives the median time.
const _rounds = 9;

/// The number of video frames that the benchmark measures.
const _videoFrames = 60;

/// Measures `QrDecoder.decode` on grayscale frames of the sizes of a video camera.
///
/// Each frame has a light background with a gradient and a noise of 8 levels, as the brightness plane of a camera in
/// good light. The codes fill one third of the height together, as codes that a person holds in front of the camera.
/// The report gives the median time of a decode of all the codes and of a decode with `stopAtFirst`. The last two columns
/// have the median and the 95th percentile of the time of `QrVideoDecoder.decode`.
void main() {
  print('frame   codes  all codes ms  stopAtFirst ms  video ms  video p95 ms');
  for (final size in _sizes) {
    for (final count in _codeCounts) {
      final image = _frameOf(size.width, size.height, count);
      final all = _medianMs(image, const QrDecodeOptions(), count);
      final first = _medianMs(image, const QrDecodeOptions(stopAtFirst: true), math.min(count, 1));
      final video = _videoMs(image, count);
      print(
        '${size.name.padRight(6)}${count.toString().padLeft(6)}'
        '${all.toStringAsFixed(1).padLeft(14)}${first.toStringAsFixed(1).padLeft(16)}'
        '${video.median.toStringAsFixed(1).padLeft(10)}${video.high.toStringAsFixed(1).padLeft(14)}',
      );
    }
  }
}

/// Decodes [image] with [options] one time to prepare, then [_rounds] times. Gives the median time in milliseconds.
///
/// If the decoder does not read [expected] codes, the benchmark stops, because the time is then not correct.
double _medianMs(QrImage image, QrDecodeOptions options, int expected) {
  final state = QrDecoderState();
  final read = QrDecoder.decode(image, state: state, options: options).valueOrNull?.length;
  if (read != expected) throw StateError('read ${read ?? 'no'} codes, and expected $expected');
  final times = <int>[];
  for (var round = 0; round < _rounds; round++) {
    final watch = Stopwatch()..start();
    QrDecoder.decode(image, state: state, options: options);
    times.add(watch.elapsedMicroseconds);
  }
  times.sort();
  return times[_rounds ~/ 2] / 1000;
}

/// Decodes [frame] as each frame of a video. Gives the median time and the 95th percentile in milliseconds.
///
/// If a frame does not give [expected] codes, the benchmark stops.
({double median, double high}) _videoMs(QrImage frame, int expected) {
  final decoder = QrVideoDecoder();
  final times = <int>[];
  for (var i = 0; i < 2 * _videoFrames; i++) {
    final watch = Stopwatch()..start();
    final read = decoder.decode(frame).valueOrNull?.length;
    if (i >= _videoFrames) times.add(watch.elapsedMicroseconds);
    if (read != expected) throw StateError('read ${read ?? 'no'} codes, and expected $expected');
  }
  times.sort();
  return (median: times[_videoFrames ~/ 2] / 1000, high: times[_videoFrames * 95 ~/ 100] / 1000);
}

/// Draws [count] codes in a row in the center of a frame of [width] x [height] pixels.
QrImage _frameOf(int width, int height, int count) {
  final random = math.Random(width + count);
  final data = Uint8List(width * height);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      data[y * width + x] = 200 - 40 * x ~/ width + random.nextInt(8);
    }
  }
  final codes = [for (var index = 0; index < count; index++) _encode('https://example.com/item/$index')];
  if (codes.isEmpty) return QrImage(width: width, height: height, data: data, format: .grayscale);
  final side = codes.first.width;
  final scale = math.max(1, math.min(height ~/ (3 * side), width ~/ (count * side + count)));
  var left = (width - count * side * scale) ~/ 2;
  final top = (height - side * scale) ~/ 2;
  for (final code in codes) {
    for (var y = 0; y < side * scale; y++) {
      for (var x = 0; x < side * scale; x++) {
        if (code.get(x: x ~/ scale, y: y ~/ scale)) data[(top + y) * width + left + x] = 30 + random.nextInt(8);
      }
    }
    left += side * scale;
  }
  return QrImage(width: width, height: height, data: data, format: .grayscale);
}

/// Returns the code of [text], with a border of 4 modules. Stops the benchmark if the encoder fails.
Bitmap _encode(String text) => switch (encodeQR(text: text)) {
  QrSuccess(:final value) => value.toBitmap(border: 4),
  final QrFailure<QrSymbol> failure => throw StateError('$failure'),
};
