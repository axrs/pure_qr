import 'package:pure_qr/src/binarizer.dart';
import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/despeckle.dart';
import 'package:pure_qr/src/enlarger.dart';
import 'package:pure_qr/src/measured_image.dart';
import 'package:pure_qr/src/pyramid.dart';
import 'package:pure_qr/src/tone.dart';

/// An image in black and white, whose sides are the sides of the source, divided by `scale`.
///
/// The scale is less than 1 if the bitmap is larger than the source. The grayscale image `gray` shows the same.
///
/// A bitmap with `hasNoise` has many false patterns.
typedef Variant = ({Bitmap bitmap, PyramidLevel gray, double scale, bool hasNoise});

/// Returns the forms of the image [source] in which a scanner looks for codes, from the most useful to the least useful.
///
/// The caller gets one variant at a time, and the function creates the next variant only when the caller needs it. The
/// variants with noise need the most time, and they are the last.
Iterable<Variant> variantsOf(BinarizedImage source) => clearVariantsOf(source).followedBy(noisyVariantsOf(source));

/// Returns the first variants of [variantsOf], which have no noise.
Iterable<Variant> clearVariantsOf(BinarizedImage source) sync* {
  final (:measured, :bitmap) = source;
  final variants = [_variantOf(bitmap, (image: measured.gray, scale: 1))];
  yield variants.first;

  final images = [measured];
  for (final level in pyramidOf(measured.gray).skip(1)) {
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
}

Variant _variantOf(Bitmap bitmap, PyramidLevel gray, {bool hasNoise = false}) =>
    (bitmap: bitmap, gray: gray, scale: gray.scale.toDouble(), hasNoise: hasNoise);

/// Returns the last variants of [variantsOf]. They are for codes in a shadow and for codes with very small modules.
Iterable<Variant> noisyVariantsOf(BinarizedImage source) sync* {
  final gray = source.measured.gray;
  final bright = (image: brightenShadows(gray), scale: 1);
  yield* _enlarged(bright);
  yield _variantOf(
    MeasuredImage.of(bright.image, buffers: .new()).toBitmap(sensitivity: .high),
    bright,
    hasNoise: true,
  );
  yield* _enlarged((image: gray, scale: 1));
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
