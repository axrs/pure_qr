import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/decoder_state.dart';
import 'package:pure_qr/src/despeckle.dart';
import 'package:pure_qr/src/image.dart';
import 'package:pure_qr/src/measured_image.dart';
import 'package:pure_qr/src/pyramid.dart';

/// An image in black and white. Its sides are the sides of the source, divided by `scale`.
typedef Variant = ({Bitmap bitmap, int scale});

/// Returns the forms of [image] in which a scanner looks for codes, from the most useful to the least useful.
///
/// The caller gets one variant at a time, and the function creates the next variant only when the caller needs it.
Iterable<Variant> variantsOf(QrImage image, {required QrDecoderState state}) sync* {
  final buffers = buffersOf(state);
  final source = MeasuredImage.of(image, buffers: buffers);
  final bitmaps = [(bitmap: source.toBitmap(out: buffers.binarized), scale: 1)];
  yield bitmaps.first;

  final images = [(image: source, scale: 1)];
  for (final level in pyramidOf(source.gray).skip(1)) {
    final smaller = MeasuredImage.of(level.image, buffers: .new());
    images.add((image: smaller, scale: level.scale));
    bitmaps.add((bitmap: smaller.toBitmap(), scale: level.scale));
    yield bitmaps.last;
  }
  for (final (:image, :scale) in images) {
    yield (bitmap: image.toBitmap(sensitivity: .high), scale: scale);
  }
  yield* bitmaps.map(_negate);
  yield* bitmaps.expand(_smooth);
}

/// Returns the variant without noise, and its negative.
Iterable<Variant> _smooth(Variant variant) sync* {
  final smooth = (bitmap: despeckle(variant.bitmap), scale: variant.scale);
  yield smooth;
  yield _negate(smooth);
}

/// Returns the variant for a light code on a dark background.
Variant _negate(Variant variant) => (bitmap: variant.bitmap.negated(), scale: variant.scale);
