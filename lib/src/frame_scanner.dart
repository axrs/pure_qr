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
import 'package:pure_qr/src/video_tiles.dart';

/// One form of the image, with the patterns that the scanner found in it.
///
/// The trios do not include the patterns of a code that the scanner found, also if it found the code later.
typedef _View = ({Variant variant, List<Pattern> patterns, Iterable<FinderPoints> trios});

/// Reads the modules of a candidate in different ways.
typedef _Sampler<T> = Iterable<DetectedCode> Function(Variant variant, T candidate, {DecoderBuffers? buffers});

/// One of this number of frames gets all the fast variants, and the other frames get a slow variant.
const _completeInterval = 4;

/// The part of the time for one frame that the fast variants can use, if the frame also gets a slow variant.
const _fastShare = 0.7;

/// The number of candidates from the first candidate of one frame to the first candidate of the next frame.
const _candidateStep = 13;

/// The number of candidates that a slow pass always tries for each variant.
const _minCandidates = 3;

/// A frame of a video: its number, and a function that returns the part of the time for the frame that is over.
typedef VideoTurn = ({int index, double Function() elapsedShare});

/// Finds all the codes of one image.
///
/// The scanner reads the image in different forms, because a code can be clear in one form and not in another.
final class FrameScanner {
  /// Creates a scanner for one image. The scan writes to the buffers of a state, which `_binarized` also uses.
  FrameScanner(this._image, this._binarized, {required this._options, required this._state, this._turn});

  final QrImage _image;
  final BinarizedImage _binarized;
  final QrDecodeOptions _options;
  final QrDecoderState _state;

  /// The frame of the video, or `null` for an image. The search in an image has no limit of time.
  final VideoTurn? _turn;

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
    if (_turn case (:final index, elapsedShare: _)?) {
      yield* _scanTurn(index);
      return;
    }
    if (!_options.stopAtFirst) {
      yield* _scanVariants(variantsOf(_binarized));
      return;
    }
    yield* _scanVariants(clearVariantsOf(_binarized));
    yield* _scanVariants(noisyVariantsOf(_binarized));
  }

  /// Finds the codes in one frame of a video.
  ///
  /// This does the fastest work of [scan], and only a part of the other work. The next turns do the other parts. The slow
  /// variant always gets a part of the time.
  Iterable<QrDecodeResult> _scanTurn(int turn) sync* {
    final isComplete = turn % _completeInterval == 0;
    yield* _scanVariants(fastVariantsOf(_binarized, isComplete: isComplete), share: isComplete ? 1 : _fastShare);
    if (isComplete) return;
    // The frames with all the fast variants do not count, so that no tile is missing.
    final tileTurn = turn - turn ~/ _completeInterval - 1;
    yield* _scanVariants(tileVariantsOf(_binarized.measured.gray, turn: tileTurn));
  }

  /// Finds the codes in the [variants]. In a video, the slow passes stop after the part [share] of the time.
  Iterable<QrDecodeResult> _scanVariants(Iterable<Variant> variants, {double share = 1}) sync* {
    final views = <_View>[];
    for (final variant in variants) {
      final view = _viewOf(variant);
      views.add(view);
      if (!variant.hasNoise) yield* _readAll(view.trios, variant, _sampleFlat);
    }
    for (final (:variant, :trios, patterns: _) in views) {
      yield* _readAll(_inTime(trios, share: share), variant, sampleBentTrio);
    }
    for (final (:variant, :patterns, trios: _) in views) {
      final pairs = _inTime(
        searchPairs(patterns, isFree: (pattern) => _isFree(_inImage(pattern, variant))),
        share: share,
      );
      yield* _readAll(pairs, variant, samplePartialTrio);
    }
  }

  /// Returns the [candidates] of a slow pass, until there is no more time. The first candidates do not need time.
  Iterable<T> _inTime<T>(Iterable<T> candidates, {required double share}) {
    final turn = _turn;
    if (turn == null) return candidates;
    final all = candidates.toList();
    // The time is not always sufficient for all the candidates, so the first one changes. The most probable candidates
    // are at the start of the list, so each second frame starts with them.
    final first = turn.index.isEven || all.isEmpty ? 0 : turn.index * _candidateStep % all.length;
    final ordered = all.skip(first).followedBy(all.take(first));
    return ordered
        .take(_minCandidates)
        .followedBy(ordered.skip(_minCandidates).takeWhile((_) => turn.elapsedShare() < share));
  }

  _View _viewOf(Variant variant) {
    final patterns = withoutNoise(findPatterns(variant.bitmap), minModuleSize: variant.minModuleSize);
    final trios = searchTrios(patterns, isFree: (pattern) => _isFree(_inImage(pattern, variant)));
    return (variant: variant, patterns: patterns, trios: trios);
  }

  /// Returns the code of each of the [candidates] that is a code. The function [sample] reads its modules.
  Iterable<QrDecodeResult> _readAll<T>(Iterable<T> candidates, Variant variant, _Sampler<T> sample) sync* {
    for (final candidate in candidates) {
      final result = _tryRead(variant, sample(variant, candidate, buffers: buffersOf(_state)));
      if (result != null) yield result;
    }
  }

  /// Returns the [pattern] of a [variant] at its position in the image.
  static Pattern _inImage(Pattern pattern, Variant variant) =>
      pattern.scaledBy(variant.scale).movedBy(variant.origin.x, variant.origin.y);

  /// Returns `true` if [pattern] is not in a code that the scanner found.
  bool _isFree(Pattern pattern) => !_frames.contains((x: pattern.x, y: pattern.y));

  /// Returns the result of the first of the [samples] that is correct.
  QrDecodeResult? _tryRead(Variant variant, Iterable<DetectedCode> samples) {
    for (final sample in samples) {
      final points = [for (final point in sample.points) _inImage(point, variant)];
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
