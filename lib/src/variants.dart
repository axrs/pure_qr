import 'package:pure_qr/src/binarizer.dart';
import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/decoder_state.dart';
import 'package:pure_qr/src/despeckle.dart';
import 'package:pure_qr/src/image.dart';
import 'package:pure_qr/src/pyramid.dart';

/// An image in black and white. Its sides are the sides of the source, divided by `scale`.
typedef Variant = ({Bitmap bitmap, int scale});

/// Returns the forms of [image] in which a scanner looks for codes, from the most useful to the least useful.
///
/// The caller gets one variant at a time, and the function creates the next variant only when the caller needs it.
Iterable<Variant> variantsOf(QrImage image, {required QrDecoderState state}) sync* {
  final bitmaps = [(bitmap: Binarizer.toBitmap(image, state: state), scale: 1)];
  yield bitmaps.first;

  // The binarizer left the brightness of the image in the state.
  final levels = [...pyramidOf(_brightnessOf(image, state))];
  for (final (:image, :scale) in levels.skip(1)) {
    bitmaps.add((bitmap: Binarizer.toBitmap(image), scale: scale));
    yield bitmaps.last;
  }
  for (final (:image, :scale) in levels) {
    yield (bitmap: Binarizer.toBitmap(image, sensitivity: .high), scale: scale);
  }
  yield* bitmaps.map(_negate);
  for (final (:bitmap, :scale) in bitmaps) {
    final smooth = (bitmap: despeckle(bitmap), scale: scale);
    yield smooth;
    yield _negate(smooth);
  }
}

QrImage _brightnessOf(QrImage image, QrDecoderState state) {
  final QrImage(:width, :height) = image;
  final data = buffersOf(state).brightness(width * height);
  return QrImage(width: width, height: height, data: data, format: .grayscale);
}

/// Returns the variant for a light code on a dark background.
Variant _negate(Variant variant) => (bitmap: variant.bitmap.negated(), scale: variant.scale);
