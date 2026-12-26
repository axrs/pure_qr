import 'package:pure_qr/src/binarizer.dart';
import 'package:pure_qr/src/bitmap.dart';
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
/// The first pixel of the bitmap is at `origin` in the source. A bitmap with `hasNoise` has many false patterns.
typedef Variant = ({Bitmap bitmap, PyramidLevel gray, double scale, Origin origin, bool hasNoise});

/// A position in the source: the first pixel of a tile. The full image has the position 0, 0.
typedef Origin = ({int x, int y});

const Origin _start = (x: 0, y: 0);

/// Returns the forms of the image [source] in which a scanner looks for codes, from the most useful to the least useful.
///
/// The caller gets one variant at a time, and the function creates the next variant only when the caller needs it. The
/// variants with noise need the most time, and they are the last.
Iterable<Variant> variantsOf(BinarizedImage source) => clearVariantsOf(source).followedBy(noisyVariantsOf(source));

/// Returns the first variants of [variantsOf], which have no noise.
Iterable<Variant> clearVariantsOf(BinarizedImage source) => _clearVariantsOf(source, hasPale: true, isComplete: true);

/// Returns the fast variants of [clearVariantsOf], for one frame of a video.
///
/// If [isComplete] is `false`, the variants for negative codes and for prints with dots are missing. The variant for pale
/// codes with the full size is always missing, because it is slow.
Iterable<Variant> fastVariantsOf(BinarizedImage source, {required bool isComplete}) =>
    _clearVariantsOf(source, hasPale: false, isComplete: isComplete);

Iterable<Variant> _clearVariantsOf(BinarizedImage source, {required bool hasPale, required bool isComplete}) sync* {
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
  if (!isComplete) return;
  for (final (index, image) in images.indexed.skip(hasPale ? 0 : 1)) {
    yield _variantOf(image.toBitmap(sensitivity: .high), variants[index].gray);
  }
  yield* variants.map(_negate);
  yield* variants.expand(_smooth);
}

Variant _variantOf(Bitmap bitmap, PyramidLevel gray, {Origin origin = _start, bool hasNoise = false}) =>
    (bitmap: bitmap, gray: gray, scale: gray.scale.toDouble(), origin: origin, hasNoise: hasNoise);

/// Returns the last variants of [variantsOf]. They are for codes in a shadow and for codes with very small modules.
Iterable<Variant> noisyVariantsOf(BinarizedImage source) sync* {
  final gray = source.measured.gray;
  yield* shadowVariantsOf(gray, _start);
  yield* smallVariantsOf(gray, _start);
}

/// Returns the variant for pale codes of [gray], whose first pixel is at [origin] in the source.
Iterable<Variant> paleVariantsOf(QrImage gray, Origin origin) sync* {
  yield _sensitive((image: gray, scale: 1), origin: origin);
}

/// Returns the variants for codes in a shadow of [gray], whose first pixel is at [origin] in the source.
Iterable<Variant> shadowVariantsOf(QrImage gray, Origin origin) sync* {
  final bright = brightenShadows(gray);
  yield* smallVariantsOf(bright, origin);
  yield _sensitive((image: bright, scale: 1), origin: origin, hasNoise: true);
}

/// Returns the variant for very small modules of [gray], whose first pixel is at [origin] in the source.
Iterable<Variant> smallVariantsOf(QrImage gray, Origin origin) sync* {
  final bitmap = enlarge(gray);
  if (bitmap == null) return;
  yield (bitmap: bitmap, gray: (image: gray, scale: 1), scale: 1 / kEnlargement, origin: origin, hasNoise: true);
}

Variant _sensitive(PyramidLevel gray, {required Origin origin, bool hasNoise = false}) => _variantOf(
  MeasuredImage.of(gray.image, buffers: .new()).toBitmap(sensitivity: .high),
  gray,
  origin: origin,
  hasNoise: hasNoise,
);

/// Returns the variant without noise, and its negative.
Iterable<Variant> _smooth(Variant variant) sync* {
  final smooth = _variantOf(despeckle(variant.bitmap), variant.gray);
  yield smooth;
  yield _negate(smooth);
}

/// Returns the variant for a light code on a dark background.
Variant _negate(Variant variant) => _variantOf(variant.bitmap.negated(), variant.gray);
