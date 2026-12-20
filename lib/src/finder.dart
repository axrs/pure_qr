import 'dart:math' as math;

import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/debug.dart';
import 'package:pure_qr/src/decoder_state.dart';
import 'package:pure_qr/src/finder_scanner.dart';
import 'package:pure_qr/src/image_point.dart';
import 'package:pure_qr/src/pattern.dart';

/// The largest relative difference between the sides of a trio and the sides of a half square.
const _sideTolerance = 0.2;

/// The largest distance between two finder patterns, in modules. Version 40 has 170, and the rest is for errors of the
/// measurement.
const _maxSideModules = 180.0;

/// Finds the three finder patterns of one code in [bitmap].
///
/// The parameter [exhaustive] is for `collectFinderCandidates`. If [strict] is `true`, the trio must agree with
/// [isValidTrio].
///
/// Throws an [Exception] if there is no trio.
FinderPoints findFinder(Bitmap bitmap, {bool exhaustive = false, bool strict = true, DecoderBuffers? buffers}) {
  final found = collectFinderCandidates(bitmap, exhaustive: exhaustive, buffers: buffers);
  qrLog(() => 'Detector.findFinder: found ${found.length} candidates');
  if (found.length < 3) throw Exception('Finder: len(found) = ${found.length}');

  found.sort((a, b) => a.moduleSize.compareTo(b.moduleSize));
  final trio = _bestTrio(found, strict: strict);
  if (trio == null) throw Exception('cannot find finder');
  return orderTrio(trio.$1, trio.$2, trio.$3);
}

/// Returns the trio that is nearest to a half square. The list [found] goes from the smallest to the largest module size.
(Pattern, Pattern, Pattern)? _bestTrio(List<Pattern> found, {required bool strict}) {
  (Pattern, Pattern, Pattern)? best;
  var bestScore = double.infinity;
  for (var i = 0; i < found.length - 2; i++) {
    for (var j = i + 1; j < found.length - 1; j++) {
      for (var k = j + 1; k < found.length; k++) {
        final (a, b, c) = (found[i], found[j], found[k]);
        if (c.moduleSize > a.moduleSize * 1.4) break;
        if (strict && !isValidTrio(a, b, c)) continue;
        final score = _scoreOf(a, b, c);
        if (score >= bestScore) continue;
        bestScore = score;
        best = (a, b, c);
      }
    }
  }
  return best;
}

/// Returns 0 for a half square, and a larger value for a triangle that is less similar to it.
double _scoreOf(Pattern a, Pattern b, Pattern c) {
  final ab = squaredDistanceBetween(centerOf(a), centerOf(b));
  final bc = squaredDistanceBetween(centerOf(b), centerOf(c));
  final ac = squaredDistanceBetween(centerOf(a), centerOf(c));
  final longest = math.max(ab, math.max(bc, ac));
  final (side1, side2) = longest == ab ? (bc, ac) : (longest == bc ? (ab, ac) : (ab, bc));
  return (longest - 2 * side1).abs() + (longest - 2 * side2).abs();
}

/// Returns the patterns in the order top left, top right, bottom left.
FinderPoints orderTrio(Pattern a, Pattern b, Pattern c) {
  final ab = distanceBetween(centerOf(a), centerOf(b));
  final bc = distanceBetween(centerOf(b), centerOf(c));
  final ac = distanceBetween(centerOf(a), centerOf(c));
  // The top left pattern is opposite to the longest side.
  final (topLeft, first, second) = switch (null) {
    _ when bc >= ab && bc >= ac => (a, b, c),
    _ when ac >= bc && ac >= ab => (b, a, c),
    _ => (c, a, b),
  };
  final cross = (second.x - topLeft.x) * (first.y - topLeft.y) - (second.y - topLeft.y) * (first.x - topLeft.x);
  return cross < 0 ? (topLeft, first, second) : (topLeft, second, first);
}

/// Returns `true` if the three patterns can be the finder patterns of one code.
bool isValidTrio(Pattern a, Pattern b, Pattern c) {
  final sides = [
    distanceBetween(centerOf(a), centerOf(b)),
    distanceBetween(centerOf(b), centerOf(c)),
    distanceBetween(centerOf(a), centerOf(c)),
  ]..sort();
  final sizes = [a.moduleSize, b.moduleSize, c.moduleSize]..sort();
  return _isHalfSquare(sides) && _areModulesSimilar(sizes) && _isInLargestVersion(sides.first, sizes);
}

bool _isHalfSquare(List<double> sides) {
  final [short1, short2, longest] = sides;
  if ((short1 - short2).abs() > short1 * _sideTolerance) return false;
  final expected = short1 * math.sqrt2;
  return (longest - expected).abs() <= expected * _sideTolerance;
}

bool _areModulesSimilar(List<double> sizes) => sizes.last <= sizes.first * 1.5;

bool _isInLargestVersion(double side, List<double> sizes) {
  final [size1, size2, size3] = sizes;
  return side / ((size1 + size2 + size3) / 3.0) <= _maxSideModules;
}

/// Calls [read] for the trios of patterns that can be a code, and returns the results that are not `null`.
///
/// Two trios can look valid but have patterns of different codes. Thus a pattern belongs to a trio only after [read] has
/// a result for it.
List<T> readEachTrio<T extends Object>(Bitmap bitmap, {required T? Function(FinderPoints trio) read}) {
  final found = collectFinderCandidates(bitmap, exhaustive: true);
  qrLog(() => 'Detector.readEachTrio: found ${found.length} candidates');
  // Noise has few confirmations, so the real patterns come first.
  found.sort((a, b) => b.count.compareTo(a.count));

  final used = <Pattern>{};
  final results = <T>[];
  for (var i = 0; i < found.length - 2; i++) {
    if (used.contains(found[i])) continue;
    final match = _readTrioOf(found[i], [
      for (final other in found.skip(i + 1))
        if (!used.contains(other)) other,
    ], read);
    if (match == null) continue;
    used.addAll(match.patterns);
    results.add(match.result);
  }
  return results;
}

/// Returns the first result for [first] and two patterns of [others].
({List<Pattern> patterns, T result})? _readTrioOf<T extends Object>(
  Pattern first,
  List<Pattern> others,
  T? Function(FinderPoints trio) read,
) {
  for (final (index, second) in others.indexed) {
    for (final third in others.skip(index + 1)) {
      if (!isValidTrio(first, second, third)) continue;
      final result = read(orderTrio(first, second, third));
      if (result != null) return (patterns: [first, second, third], result: result);
    }
  }
  return null;
}
