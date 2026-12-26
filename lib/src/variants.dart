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
/// The first pixel of the bitmap is at `origin` in the source. A bitmap with `hasNoise` has many false patterns. If a
/// pattern has modules that are smaller than `minModuleSize`, more than one row must show it.
typedef Variant = ({
  Bitmap bitmap,
  PyramidLevel gray,
  double scale,
  Origin origin,
  bool hasNoise,
  double minModuleSize,
});

/// A position in the source: the first pixel of a tile. The full image has the position 0, 0.
typedef Origin = ({int x, int y});

const Origin _start = (x: 0, y: 0);

/// The noise in a bitmap with a high sensitivity usually gives patterns with modules smaller than this, in pixels.
const _minSensitiveModule = 2.0;

/// The same for an enlarged bitmap.
const _minEnlargedModule = 3.5;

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
    yield _sensitive(image, scale: variants[index].gray.scale);
  }
  yield* variants.map(_negate);
  yield* variants.expand(_smooth);
}

Variant _variantOf(
  Bitmap bitmap,
  PyramidLevel gray, {
  Origin origin = _start,
  bool hasNoise = false,
  double minModuleSize = 0,
}) => (
  bitmap: bitmap,
  gray: gray,
  scale: gray.scale.toDouble(),
  origin: origin,
  hasNoise: hasNoise,
  minModuleSize: minModuleSize,
);

/// Returns the last variants of [variantsOf]. They are for codes in a shadow and for codes with very small modules.
Iterable<Variant> noisyVariantsOf(BinarizedImage source) sync* {
  final measured = source.measured;
  yield* _shadowVariantsOf(measured, _start);
  yield* _enlargedOf(measured, _start);
}

/// Returns the variant for pale codes of [gray], whose first pixel is at [origin] in the source.
Iterable<Variant> paleVariantsOf(QrImage gray, Origin origin) sync* {
  yield _sensitive(.of(gray, buffers: .new()), origin: origin);
}

/// Returns the variants for codes in a shadow of [gray], whose first pixel is at [origin] in the source.
Iterable<Variant> shadowVariantsOf(QrImage gray, Origin origin) =>
    _shadowVariantsOf(.of(gray, buffers: .new()), origin);

Iterable<Variant> _shadowVariantsOf(MeasuredImage measured, Origin origin) sync* {
  // The measurements show if the slow steps can find a code.
  if (!measured.hasContrastWith(brightenPixel)) return;
  final bright = MeasuredImage.of(brightenShadows(measured.gray), buffers: .new());
  yield* _enlargedOf(bright, origin);
  yield _sensitive(bright, origin: origin, hasNoise: true);
}

/// Returns the variant for very small modules of [gray], whose first pixel is at [origin] in the source.
Iterable<Variant> smallVariantsOf(QrImage gray, Origin origin) => _enlargedOf(.of(gray, buffers: .new()), origin);

/// Returns the variant for very small modules, or nothing if the image has no contrast.
Iterable<Variant> _enlargedOf(MeasuredImage measured, Origin origin) sync* {
  final gray = measured.gray;
  final bitmap = enlarge(gray, measured.contrast);
  if (bitmap == null) return;
  yield (
    bitmap: bitmap,
    gray: (image: gray, scale: 1),
    scale: 1 / kEnlargement,
    origin: origin,
    hasNoise: true,
    minModuleSize: _minEnlargedModule,
  );
}

Variant _sensitive(MeasuredImage measured, {int scale = 1, Origin origin = _start, bool hasNoise = false}) =>
    _variantOf(
      measured.toBitmap(sensitivity: .high),
      (image: measured.gray, scale: scale),
      origin: origin,
      hasNoise: hasNoise,
      minModuleSize: _minSensitiveModule,
    );

/// Returns the variant without noise, and its negative.
Iterable<Variant> _smooth(Variant variant) sync* {
  final smooth = _variantOf(despeckle(variant.bitmap), variant.gray);
  yield smooth;
  yield _negate(smooth);
}

/// Returns the variant for a light code on a dark background.
Variant _negate(Variant variant) => _variantOf(variant.bitmap.negated(), variant.gray);
