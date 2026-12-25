import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_codes/pure_codes.dart';

import '../../benchmark/ring/scene.dart';

/// A text with 87 characters.
const sampleText = 'https://www.kunsthalle-bremen.de/en/view/exhibitions/exb-page/sunken-harbour?slot=1430';

/// Returns the code of [text]. The test fails if there is no code.
RingSymbol ringOf(String text, {RingOpts opts = const RingOpts()}) => switch (encodeRing(text: text, opts: opts)) {
  CodeSuccess(:final value) => value,
  CodeFailure(:final reason) => throw StateError('No code: $reason'),
};

/// Returns the codes that the decoder reads in [image].
List<RingResult> readRings(CodeImage image) => RingDecoder.decode(image).valueOrNull ?? const [];

/// Returns the texts in a photo of the code of [sampleText].
List<String> readScene(Scene scene, {int border = 1}) {
  final image = scene.photograph(ringOf(sampleText).toBitmap(border: border), math.Random(1));
  return [for (final result in readRings(image)) result.text];
}

/// Returns a gray image with the brightness [paper], and the [images] on it from left to right.
CodeImage sheetOf(List<CodeImage> images, {int paper = 255, int margin = 24}) {
  final width = images.fold(margin, (sum, image) => sum + image.width + margin);
  final height = images.map((image) => image.height).reduce(math.max) + 2 * margin;
  final data = Uint8List(width * height)..fillRange(0, width * height, paper);
  var left = margin;
  for (final image in images) {
    for (var y = 0; y < image.height; y++) {
      final row = image.data.sublist(y * image.width, (y + 1) * image.width);
      data.setAll((y + margin) * width + left, row);
    }
    left += image.width + margin;
  }
  return CodeImage(width: width, height: height, data: data, format: .grayscale);
}

/// Returns [image] with the brightness of each pixel from [brightnessOf].
CodeImage mapPixels(CodeImage image, int Function(int x, int y) brightnessOf) => CodeImage(
  width: image.width,
  height: image.height,
  data: .fromList([for (var i = 0; i < image.data.length; i++) brightnessOf(i % image.width, i ~/ image.width)]),
  format: .grayscale,
);
