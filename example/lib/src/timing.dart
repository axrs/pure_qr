import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:camera/camera.dart' show ResolutionPreset;
import 'package:pure_qr/pure_qr.dart';

/// The size of a frame at each resolution, in pixels.
///
/// The size of `max` changes with the phone. Many phones give 12 megapixels.
const frameSizes = {
  ResolutionPreset.medium: (width: 720, height: 480),
  ResolutionPreset.high: (width: 1280, height: 720),
  ResolutionPreset.veryHigh: (width: 1920, height: 1080),
  ResolutionPreset.max: (width: 4000, height: 3000),
};

/// The highest number of frames for each second that most cameras give.
const maxCameraFramesPerSecond = 30;

/// The text of the code in a test image.
const testText = 'https://pub.dev/packages/pure_qr';

/// The number of decodes that give the median of one measurement. The frames of a video do not have the same work, so the
/// video mode needs more of them.
const _rounds = 5;
const _videoRounds = 40;

/// Returns a grayscale image of [width] x [height] pixels, with one code in its center.
///
/// The code fills one third of the height, as a code that a person holds in front of the camera. The background
/// changes from light to a little darker, as the light in a room. Each pixel has a noise of 8 levels, as the
/// brightness plane of a camera in good light. `task benchmark:video` uses the same noise.
QrImage testImageOf({required int width, required int height}) {
  final random = math.Random(width);
  final code = encodeQR(text: testText).valueOrNull?.toBitmap() ?? Bitmap(width: 0, height: 0);
  final scale = math.max(1, height ~/ (3 * math.max(1, code.width)));
  final left = (width - code.width * scale) ~/ 2;
  final top = (height - code.height * scale) ~/ 2;
  final bytes = Uint8List(width * height);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final codeX = (x - left) ~/ scale;
      final codeY = (y - top) ~/ scale;
      final isDark = x >= left && y >= top && code.isInside(x: codeX, y: codeY) && code.get(x: codeX, y: codeY);
      bytes[y * width + x] = (isDark ? 30 : 200 - 40 * x ~/ width) + random.nextInt(8);
    }
  }
  return QrImage(width: width, height: height, data: bytes, format: ImageFormat.grayscale);
}

/// Decodes [image] with [options] one time to prepare the decoder. Then gives the median time of [rounds] decodes.
///
/// If [isVideo] is `true`, each decode is for the next frame of a video.
Duration medianDecodeTime(QrImage image, QrDecodeOptions options, {bool isVideo = false, int? rounds}) {
  final state = QrDecoderState();
  final video = QrVideoDecoder();
  void decode() =>
      isVideo ? video.decode(image, options: options) : QrDecoder.decode(image, state: state, options: options);

  decode();
  final times = <Duration>[];
  for (var round = 0; round < (rounds ?? (isVideo ? _videoRounds : _rounds)); round++) {
    final watch = Stopwatch()..start();
    decode();
    times.add(watch.elapsed);
  }
  times.sort();
  return times[times.length ~/ 2];
}

/// Gives the median decode time of a test image at [resolution], with [options].
///
/// The decodes run in a new isolate, so the user interface stays smooth.
Future<Duration> measureDecodeTime(ResolutionPreset resolution, QrDecodeOptions options, {bool isVideo = false}) {
  final size = frameSizes[resolution] ?? frameSizes[ResolutionPreset.high];
  final (:width, :height) = size ?? (width: 1280, height: 720);
  return Isolate.run(
    () => medianDecodeTime(
      testImageOf(width: width, height: height),
      options,
      isVideo: isVideo,
    ),
  );
}

/// Gives the number of frames for each second that a decode of [time] allows, from 1 to [maxCameraFramesPerSecond].
int framesPerSecondFor(Duration time) {
  if (time <= Duration.zero) return maxCameraFramesPerSecond;
  return (Duration.microsecondsPerSecond ~/ time.inMicroseconds).clamp(1, maxCameraFramesPerSecond);
}
