import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/decoder_state.dart';
import 'package:pure_qr/src/image.dart';
import 'package:pure_qr/src/image_point.dart';
import 'package:pure_qr/src/measured_image.dart';
import 'package:pure_qr/src/pyramid.dart';
import 'package:pure_qr/src/ring/gap_closer.dart';
import 'package:pure_qr/src/ring/gray_view.dart';
import 'package:pure_qr/src/ring/header_reader.dart';
import 'package:pure_qr/src/ring/module_reader.dart';
import 'package:pure_qr/src/ring/quad.dart';
import 'package:pure_qr/src/ring/region.dart';
import 'package:pure_qr/src/ring/ring_frame.dart';
import 'package:pure_qr/src/ring/ring_headers.dart';
import 'package:pure_qr/src/ring/ring_layout.dart';
import 'package:pure_qr/src/ring/ring_result.dart';
import 'package:pure_qr/src/ring/word_reader.dart';

/// The smallest side of the region of a code, in pixels.
const _minCodeSide = 26;

/// The largest number of regions that the scanner examines in one form of the image.
const _maxRegions = 80;

/// The distance of `closeGaps`, in pixels. A scratch in a ring can have two times this width.
const _gapDistance = 2;

/// The score of a header that is almost certainly correct. Pseudorandom modules give up to 0.56.
const _clearScore = 0.6;

/// One size of the image, in gray and in black and white.
typedef _View = ({GrayView gray, Bitmap bitmap, int scale});

/// Finds the Ring Codes of one image.
final class RingScanner {
  /// The corners of the codes that the scanner found, in the pixels of the image.
  final List<Quad> _found = [];

  /// Finds the codes one after the other. The scanner looks for the next code only when the caller needs it.
  ///
  /// The scanner uses a smaller copy of the image only if the copy before it has no code.
  Iterable<RingResult> scan(QrImage image) sync* {
    final original = MeasuredImage.of(image, buffers: DecoderBuffers());
    for (final (image: copy, :scale) in pyramidOf(original.gray)) {
      final measured = scale == 1 ? original : MeasuredImage.of(copy, buffers: DecoderBuffers());
      yield* _scanView((gray: GrayView(copy), bitmap: measured.toBitmap(), scale: scale));
      if (_found.isNotEmpty) return;
    }
  }

  /// Reads the codes of one view. If there is no code, the scanner closes the gaps in dark and then in light rings.
  Iterable<RingResult> _scanView(_View view) sync* {
    yield* _readRegions(findRegions(view.bitmap, minSide: _minCodeSide, limit: _maxRegions), view);
    for (final isDark in const [true, false]) {
      if (_found.isNotEmpty) return;
      final closed = closeGaps(view.bitmap, isDark: isDark, distance: _gapDistance);
      final regions = findRegions(closed, minSide: _minCodeSide, limit: _maxRegions);
      yield* _readRegions(regions.where((region) => region.isDark == isDark), view);
    }
  }

  /// Reads the codes whose ring is one of the [regions]. The search for bent sides is slow, so it is the last.
  Iterable<RingResult> _readRegions(Iterable<Region> regions, _View view) sync* {
    final candidates = [
      for (final region in regions)
        if (quadOf(outlineOf(region)) case final quad?)
          (edges: RingEdges(quad, isDark: region.isDark, bitmap: view.bitmap, gray: view.gray), quad: quad),
    ];
    for (final matchesOf in [_matchStraight, _matchBent]) {
      for (final (:edges, :quad) in candidates) {
        if (_isInCode(middleOf(quad), scale: view.scale)) continue;
        if (_readFirst(matchesOf(edges, view.gray), view) case final result?) yield result;
      }
    }
  }

  bool _isInCode(ImagePoint point, {required int scale}) =>
      _found.any((code) => isInQuad(code, (x: point.x * scale, y: point.y * scale)));

  /// Returns the code of the first of the [matches] that has a correct text.
  RingResult? _readFirst(List<HeaderMatch> matches, _View view) {
    for (final match in matches) {
      final content = _readMatch(match, view.gray);
      if (content != null) return _resultOf(match, content, scale: view.scale);
    }
    return null;
  }

  RingResult _resultOf(HeaderMatch match, RingContent content, {required int scale}) {
    final HeaderMatch(:grid, :parityLevel) = match;
    final side = grid.size.toDouble();
    final corners = [
      for (final (u, v) in [(0.0, 0.0), (side, 0.0), (side, side), (0.0, side)])
        if (grid.pointAt(u, v) case final point) (x: point.x * scale, y: point.y * scale),
    ];
    final isMirrored = grid.orientation >= kOrientations ~/ 2;
    _found.add(isMirrored ? corners.reversed.toList() : corners);
    return RingResult(
      text: content.text,
      corners: corners,
      size: grid.size,
      parityPercent: parityPercentOf(parityLevel),
      repairedWords: content.repairedWords,
      isMirrored: isMirrored,
      isInverted: grid.isInverted,
    );
  }
}

/// Returns the readings of the header with straight sides.
List<HeaderMatch> _matchStraight(RingEdges edges, GrayView gray) => switch (edges.straight) {
  final frame? => matchHeaders(findRingGrids(frame, isDark: edges.isDark, gray: gray), gray),
  null => const [],
};

/// The smallest and the largest bend of a side that can be a code, as a part of the side.
const _bendRange = (min: 0.003, max: 0.3);

/// The smallest bend of a side for a search with `RingFrame.drifted`, as a part of the side.
const _minDriftBend = 0.015;

/// The largest number of sizes for the search with bent sides. The correct size has very clear rings.
const _maxBentGrids = 20;

/// Returns the readings of the header with bent sides, with the best first.
List<HeaderMatch> _matchBent(RingEdges edges, GrayView gray) {
  final frame = edges.bent;
  if (frame == null) return const [];
  final bend = frame.bend / frame.shortSide;
  if (bend < _bendRange.min || bend > _bendRange.max) return const [];
  // The drift moves a position along the rings, so the rings look the same without it.
  final grids = findRingGrids(frame, isDark: edges.isDark, gray: gray);
  final frames = [frame, if (bend > _minDriftBend && grids.isNotEmpty) ...frame.drifted];
  return matchHeaders([
    for (final frame in frames)
      for (final grid in grids.take(_maxBentGrids)) grid.withFrame(frame),
  ], gray);
}

/// Reads the content with each form of the modules, until one is correct.
RingContent? _readMatch(HeaderMatch match, GrayView gray) {
  final HeaderMatch(:grid, :parityLevel, :score) = match;
  final layout = RingLayout.of(grid.size);
  for (final modules in readModuleForms(
    grid,
    gray,
    header: score >= _clearScore ? ringHeadersOf(grid.size)[parityLevel] : null,
  )) {
    final content = readContent(layout, modules, parityLevel: parityLevel);
    if (content != null) return content;
  }
  return null;
}
