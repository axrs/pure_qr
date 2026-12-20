import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/decoder_state.dart';
import 'package:pure_qr/src/despeckle.dart';
import 'package:pure_qr/src/enlarger.dart';
import 'package:pure_qr/src/image.dart';
import 'package:pure_qr/src/measured_image.dart';
import 'package:pure_qr/src/pyramid.dart';
import 'package:pure_qr/src/tone.dart';

/// An image in black and white, whose sides are the sides of the source, divided by `scale`.
///
/// The scale is less than 1 if the bitmap is larger than the source. The grayscale image `gray` shows the same.
///
/// A bitmap with `hasNoise` has many false patterns.
typedef Variant = ({Bitmap bitmap, PyramidLevel gray, double scale, bool hasNoise});

/// Returns the forms of [image] in which a scanner looks for codes, from the most useful to the least useful.
///
/// The caller gets one variant at a time, and the function creates the next variant only when the caller needs it.
Iterable<Variant> variantsOf(QrImage image, {required QrDecoderState state}) sync* {
  final buffers = buffersOf(state);
  final source = MeasuredImage.of(image, buffers: buffers);
  final variants = [_variantOf(source.toBitmap(out: buffers.binarized), (image: source.gray, scale: 1))];
  yield variants.first;

  final images = [source];
  for (final level in pyramidOf(source.gray).skip(1)) {
    final smaller = MeasuredImage.of(level.image, buffers: .new());
    images.add(smaller);
    variants.add(_variantOf(smaller.toBitmap(), level));
    yield variants.last;
  }
  for (final (index, image) in images.indexed) {
    yield _variantOf(image.toBitmap(sensitivity: .high), variants[index].gray);
  }
  yield* variants.map(_negate);
  yield* variants.expand(_smooth);
  yield* _sensitiveOf(variants.first.gray);
}

Variant _variantOf(Bitmap bitmap, PyramidLevel gray, {bool hasNoise = false}) =>
    (bitmap: bitmap, gray: gray, scale: gray.scale.toDouble(), hasNoise: hasNoise);

/// Returns the variants of [source] for codes in a shadow and for codes with very small modules.
Iterable<Variant> _sensitiveOf(PyramidLevel source) sync* {
  final bright = (image: brightenShadows(source.image), scale: 1);
  yield* _enlarged(bright);
  yield _variantOf(
    MeasuredImage.of(bright.image, buffers: .new()).toBitmap(sensitivity: .high),
    bright,
    hasNoise: true,
  );
  yield* _enlarged(source);
}

Iterable<Variant> _enlarged(PyramidLevel gray) sync* {
  final bitmap = enlarge(gray.image);
  if (bitmap != null) yield (bitmap: bitmap, gray: gray, scale: 1 / kEnlargement, hasNoise: true);
}

/// Returns the variant without noise, and its negative.
Iterable<Variant> _smooth(Variant variant) sync* {
  final smooth = _variantOf(despeckle(variant.bitmap), variant.gray);
  yield smooth;
  yield _negate(smooth);
}

/// Returns the variant for a light code on a dark background.
Variant _negate(Variant variant) => _variantOf(variant.bitmap.negated(), variant.gray);
