import 'package:pure_qr/src/bent_sampler.dart';
import 'package:pure_qr/src/binarizer.dart';
import 'package:pure_qr/src/code_frame.dart';
import 'package:pure_qr/src/code_reader.dart';
import 'package:pure_qr/src/debug.dart';
import 'package:pure_qr/src/decode_options.dart';
import 'package:pure_qr/src/decode_result.dart';
import 'package:pure_qr/src/decoder_state.dart';
import 'package:pure_qr/src/detector.dart';
import 'package:pure_qr/src/frame_index.dart';
import 'package:pure_qr/src/image.dart';
import 'package:pure_qr/src/pair_search.dart';
import 'package:pure_qr/src/pattern.dart';
import 'package:pure_qr/src/trio_search.dart';
import 'package:pure_qr/src/variants.dart';

/// One form of the image, with the patterns that the scanner found in it.
///
/// The trios do not include the patterns of a code that the scanner found, also if it found the code later.
typedef _View = ({Variant variant, List<Pattern> patterns, Iterable<FinderPoints> trios});

/// Reads the modules of a candidate in different ways.
typedef _Sampler<T> = Iterable<DetectedCode> Function(Variant variant, T candidate, {DecoderBuffers? buffers});

/// Finds all the codes of one image.
///
/// The scanner reads the image in different forms, because a code can be clear in one form and not in another.
final class FrameScanner {
  /// Creates a scanner for one image. The scan writes to the buffers of a state, which `_binarized` also uses.
  FrameScanner(this._image, this._binarized, {required this._options, required this._state});

  final QrImage _image;
  final BinarizedImage _binarized;
  final QrDecodeOptions _options;
  final QrDecoderState _state;

  /// The positions of the codes that the scanner found.
  final FrameIndex _frames = FrameIndex();

  /// Finds the codes one after the other. The scanner looks for the next code only when the caller needs it.
  ///
  /// The first pass is fast and reads most codes. The next passes are slow, so they only use the patterns that are not in
  /// a code after the first pass.
  ///
  /// If the caller needs only one code, all the passes on the variants with no noise are before the other variants. The
  /// time to make those variants is much longer than the time of the passes.
  Iterable<QrDecodeResult> scan() sync* {
    if (!_options.stopAtFirst) {
      yield* _scanVariants(variantsOf(_binarized));
      return;
    }
    yield* _scanVariants(clearVariantsOf(_binarized));
    yield* _scanVariants(noisyVariantsOf(_binarized));
  }

  Iterable<QrDecodeResult> _scanVariants(Iterable<Variant> variants) sync* {
    final views = <_View>[];
    for (final variant in variants) {
      final view = _viewOf(variant);
      views.add(view);
      if (!variant.hasNoise) yield* _readAll(view.trios, variant, _sampleFlat);
    }
    for (final (:variant, :trios, patterns: _) in views) {
      yield* _readAll(trios, variant, sampleBentTrio);
    }
    for (final (:variant, :patterns, trios: _) in views) {
      final pairs = searchPairs(patterns, isFree: (pattern) => _isFree(pattern.scaledBy(variant.scale)));
      yield* _readAll(pairs, variant, samplePartialTrio);
    }
  }

  _View _viewOf(Variant variant) {
    final patterns = findPatterns(variant.bitmap);
    final trios = searchTrios(patterns, isFree: (pattern) => _isFree(pattern.scaledBy(variant.scale)));
    return (variant: variant, patterns: patterns, trios: trios);
  }

  /// Returns the code of each of the [candidates] that is a code. The function [sample] reads its modules.
  Iterable<QrDecodeResult> _readAll<T>(Iterable<T> candidates, Variant variant, _Sampler<T> sample) sync* {
    for (final candidate in candidates) {
      final result = _tryRead(variant, sample(variant, candidate, buffers: buffersOf(_state)));
      if (result != null) yield result;
    }
  }

  /// Returns `true` if [pattern] is not in a code that the scanner found.
  bool _isFree(Pattern pattern) => !_frames.contains((x: pattern.x, y: pattern.y));

  /// Returns the result of the first of the [samples] that is correct.
  QrDecodeResult? _tryRead(Variant variant, Iterable<DetectedCode> samples) {
    for (final sample in samples) {
      final points = [for (final point in sample.points) point.scaledBy(variant.scale)];
      final result = _tryReadCode((bits: sample.bits, points: points));
      if (result != null) return result;
    }
    return null;
  }

  /// Returns the result of [code], or `null` if the patterns are not one code or if the code has too many errors.
  QrDecodeResult? _tryReadCode(DetectedCode code) {
    final result = readCode(_image, _options, code);
    if (result == null) {
      qrLog(() => 'FrameScanner: skipping undecodable trio');
      return null;
    }
    _frames.add(CodeFrame.of(code));
    return result;
  }
}

Iterable<DetectedCode> _sampleFlat(Variant variant, FinderPoints trio, {DecoderBuffers? buffers}) =>
    sampleTrio(variant.bitmap, trio, buffers: buffers);
