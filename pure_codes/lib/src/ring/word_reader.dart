import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_codes/src/ring/erasure_rs.dart';
import 'package:pure_codes/src/ring/ring_layout.dart';
import 'package:pure_codes/src/ring/ring_payload.dart';
import 'package:pure_codes/src/ring/soft_modules.dart';

/// The number of blank modules in a word that makes the word an erasure.
///
/// The color of a blank module is wrong with a probability of 1/2. For two modules, the word is more often wrong.
const _blankLimit = 2;

/// The parity words that no erasure uses. With no free parity words, each block looks correct after the repair.
const _reserve = 3;

/// The parts of the free parity words that the attempts of [_repair] use for the words that are least certain.
const _erasureParts = [0.0, 0.3, 0.6, 1.0];

/// The text of a code, and the number of words that were wrong or blank.
typedef RingContent = ({String text, int repairedWords});

/// Reads the words of the code, repairs them, and returns the text. Returns `null` if the code has too much damage.
RingContent? readContent(RingLayout layout, SoftModules modules, {required int parityLevel}) {
  final read = _readWords(layout, modules);
  final blocks = layout.blocksOf(parityLevel);
  final data = <int>[];
  var repairedWords = 0;
  for (final (index, block) in blocks.indexed) {
    final positions = [for (var i = 0; i < block.length; i++) index + i * blocks.length];
    final words = Uint8List.fromList([for (final position in positions) read.words[position]]);
    final repaired = _repair(words, [for (final position in positions) read.certainties[position]], block.parity);
    if (repaired == null) return null;
    for (var i = 0; i < words.length; i++) {
      if (words[i] != repaired[i]) repairedWords++;
    }
    data.addAll(repaired.take(block.length - block.parity));
  }
  final text = unpackText(.fromList(data));
  return text == null ? null : (text: text, repairedWords: repairedWords);
}

/// Returns the words, and the certainty of each word: the certainty of its worst module, or -1 for a blank word.
({Uint8List words, Float32List certainties}) _readWords(RingLayout layout, SoftModules modules) {
  final words = Uint8List(layout.wordCount);
  final certainties = Float32List(layout.wordCount);
  for (var word = 0; word < words.length; word++) {
    var (value, certainty, blank) = (0, double.infinity, 0);
    for (var i = word * 8; i < word * 8 + 8; i++) {
      final module = layout.data[i];
      final color = modules.colors[module];
      value = value << 1 | ((color > 0 ? 1 : 0) ^ layout.mask[i]);
      certainty = math.min(certainty, color.abs());
      if (modules.isBlank[module]) blank++;
    }
    words[word] = value;
    certainties[word] = blank >= _blankLimit ? -1 : certainty;
  }
  return (words: words, certainties: certainties);
}

/// Repairs a block. Each attempt has more erasures than the attempt before it: first the blank words, and then the words
/// that are least certain.
Uint8List? _repair(Uint8List words, List<double> certainties, int parity) {
  final order = [for (var i = 0; i < words.length; i++) i]..sort((a, b) => certainties[a].compareTo(certainties[b]));
  final limit = math.max(0, parity - _reserve);
  final blank = math.min(limit, certainties.where((certainty) => certainty < 0).length);
  final counts = {for (final part in _erasureParts) blank + (part * (limit - blank)).floor(), 0};
  for (final count in counts) {
    final repaired = repairBlock(words, parity: parity, erasures: order.sublist(0, count));
    if (repaired != null) return repaired;
  }
  return null;
}
