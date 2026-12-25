import 'dart:typed_data';

import 'package:pure_codes/src/core/bitmap.dart';
import 'package:pure_codes/src/core/result.dart';
import 'package:pure_codes/src/core/rs.dart';
import 'package:pure_codes/src/ring/ring_headers.dart';
import 'package:pure_codes/src/ring/ring_layout.dart';
import 'package:pure_codes/src/ring/ring_opts.dart';
import 'package:pure_codes/src/ring/ring_payload.dart';
import 'package:pure_codes/src/ring/ring_symbol.dart';

/// Encodes [text] into a Ring Code: a square code with two rings around it. It is not a QR code, and only
/// `RingDecoder` can read it.
///
/// Without [opts], the code has medium error correction, and the smallest size.
///
/// The result is a [CodeFailure] in these conditions:
///
/// - [CodeFailureReason.invalidOptions]: an option has a value that is not permitted.
/// - [CodeFailureReason.textTooLong]: [text] does not fit in the selected size, or in the largest size.
CodeResult<RingSymbol> encodeRing({required String text, RingOpts opts = const RingOpts()}) {
  if (opts.problem case final problem?) return CodeFailure(.invalidOptions, problem);
  final minLevel = minParityLevelOf(opts.ecc);
  final largest = RingLayout.of(opts.size ?? kMaxRingSize);
  final words = packText(text, limit: largest.capacityOf(minLevel));
  if (words == null) return CodeFailure(.textTooLong, 'the text does not fit in a code with ${largest.size} modules');
  final layout = opts.size == null ? _smallestLayout(minLevel, words.length) : largest;
  final level = _highestLevel(layout, words.length);
  final code = _draw(layout, level, _addParity(layout, level, words));
  return CodeSuccess(RingSymbol(code, parityPercent: parityPercentOf(level)));
}

RingLayout _smallestLayout(int level, int length) => [
  for (var size = kMinRingSize; size <= kMaxRingSize; size += kRingSizeStep) size,
].map(RingLayout.of).firstWhere((layout) => layout.capacityOf(level) >= length);

/// Returns the highest parity level that has space for [length] words. Thus free space is not lost.
int _highestLevel(RingLayout layout, int length) => [
  for (var level = kParityLevels - 1; level >= 0; level--) level,
].firstWhere((level) => layout.capacityOf(level) >= length);

/// Returns all the words of the code, in the order of the modules. The words of the blocks are in turn.
Uint8List _addParity(RingLayout layout, int level, Uint8List words) {
  final blocks = layout.blocksOf(level);
  final all = Uint8List(layout.wordCount);
  var start = 0;
  for (final (index, (:length, :parity)) in blocks.indexed) {
    final end = start + length - parity;
    final data = Uint8List(length - parity);
    for (var i = start; i < end && i < words.length; i++) {
      data[i - start] = words[i];
    }
    start = end;
    for (final (i, word) in data.followedBy(Rs(eccWords: parity).encode(data)).indexed) {
      all[index + i * blocks.length] = word;
    }
  }
  return all;
}

Bitmap _draw(RingLayout layout, int level, Uint8List words) {
  final size = layout.size;
  final code = Bitmap(width: size, height: size)
    ..rectV(c: (x: 0, y: 0), size: (width: size, height: size), v: true)
    ..rectV(c: (x: 1, y: 1), size: (width: size - 2, height: size - 2), v: false);
  void draw(int module, int value) => code.set(x: module % size, y: module ~/ size, v: value == 1);

  final modules = headerModulesOf(size);
  for (final (i, value) in ringHeadersOf(size)[level].indexed) {
    draw(modules[i], value);
  }
  for (final (i, module) in layout.data.indexed) {
    // The bits after the last word have only the scrambler.
    final bit = i >> 3 < words.length ? (words[i >> 3] >> (7 - (i & 7))) & 1 : 0;
    draw(module, bit ^ layout.mask[i]);
  }
  return code;
}
