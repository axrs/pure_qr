import 'package:pure_codes/src/aztec/aztec_layout.dart';
import 'package:pure_codes/src/aztec/aztec_symbol.dart';
import 'package:pure_codes/src/aztec/aztec_text_encoder.dart';
import 'package:pure_codes/src/core/bitmap.dart';
import 'package:pure_codes/src/core/result.dart';

/// The number of words for the error correction that each code has, in addition to the percentage.
const _extraParity = 3;

/// The largest number of characters. The largest code has 19968 bits, and a digit has 4 of them.
const _maxLength = 4992;

/// Encodes [text] into an Aztec code of the smallest possible size.
///
/// The part of the code for the error correction is [minParityPercent] or more, from 5 to 90. The standard recommends 23.
/// The code uses its free space for more error correction.
///
/// A text that is not only ASCII is in UTF-8, and the code says so. The result can be a [CodeFailure]:
///
/// - [CodeFailureReason.textTooLong]: the text does not fit in the largest code.
/// - [CodeFailureReason.unsupportedText]: the text is empty.
/// - [CodeFailureReason.invalidOptions]: [minParityPercent] is not permitted.
CodeResult<AztecSymbol> encodeAztec({required String text, int minParityPercent = 23}) {
  if (minParityPercent < 5 || minParityPercent > 90) {
    return CodeFailure(.invalidOptions, 'minParityPercent is $minParityPercent, but it must be from 5 to 90');
  }
  if (text.isEmpty) return const CodeFailure(.unsupportedText, 'the text is empty');
  final bits = text.length > _maxLength ? null : aztecBitsOf(text);
  for (final layout in _layouts) {
    if (bits == null || bits.length > layout.bitCount) continue;
    final words = _wordsOf(bits, layout.wordBits);
    if (!_fits(words.length, layout, minParityPercent: minParityPercent)) continue;
    return CodeSuccess(_symbolOf(layout, words));
  }
  return const CodeFailure(.textTooLong, 'the text does not fit in the largest code');
}

/// The sizes, with the smallest first. A small full code has less space than a compact code of the same size.
final List<AztecLayout> _layouts = [
  for (var layers = 1; layers <= kMaxCompactLayers; layers++) AztecLayout(isCompact: true, layers: layers),
  for (var layers = kMaxCompactLayers; layers <= kMaxFullLayers; layers++)
    AztecLayout(isCompact: false, layers: layers),
];

bool _fits(int words, AztecLayout layout, {required int minParityPercent}) {
  final AztecLayout(:wordCount, :modeBits) = layout;
  return words <= 1 << modeBits.words &&
      wordCount - words >= (wordCount * minParityPercent / 100).ceil() + _extraParity;
}

/// Splits [bits] into words. The first bits of a word are never all the same, so the function adds bits.
///
/// Thus a word that is fully dark or fully light in an image is always damage.
List<int> _wordsOf(List<int> bits, int wordBits) {
  final words = <int>[];
  final top = (1 << wordBits) - 2;
  for (var i = 0; i < bits.length; i += wordBits) {
    var word = 0;
    for (var k = i; k < i + wordBits; k++) {
      word = word << 1 | (k < bits.length ? bits[k] : 1);
    }
    final start = word & top;
    final isStuffed = start == 0 || start == top;
    words.add(isStuffed ? (start == 0 ? 1 : top) : word);
    if (isStuffed) i--;
  }
  return words;
}

AztecSymbol _symbolOf(AztecLayout layout, List<int> data) {
  final AztecLayout(:wordBits, :wordCount) = layout;
  final words = layout.field.addParity(data, wordCount - data.length);
  final free = layout.bitCount - wordCount * wordBits;
  final code = _patternsOf(layout);
  _draw(code, layout.data.skip(free), _bitsOf(words, wordBits));
  _draw(code, layout.mode, _bitsOf(_modeWordsOf(layout, data.length), 4));
  return AztecSymbol(
    code,
    isCompact: layout.isCompact,
    layers: layout.layers,
    parityPercent: 100 * (wordCount - data.length) ~/ wordCount,
  );
}

/// Returns a code that has only its center and its reference grid.
Bitmap _patternsOf(AztecLayout layout) {
  final (size, center) = (layout.size, layout.size ~/ 2);
  return Bitmap(width: size, height: size)..rectFn(
    c: (x: 0, y: 0),
    size: (width: size, height: size),
    fn: (p, _) => layout.patternAt(p.x - center, p.y - center) ?? false,
  );
}

void _draw(Bitmap code, Iterable<int> positions, Iterable<int> bits) {
  final each = bits.iterator;
  for (final position in positions) {
    if (each.moveNext()) code.set(x: position % code.width, y: position ~/ code.width, v: each.current == 1);
  }
}

/// Returns the words of the mode message, which has the number of layers and of words of data.
List<int> _modeWordsOf(AztecLayout layout, int dataWords) {
  final (layers: _, :words, :parity) = layout.modeBits;
  final value = (layout.layers - 1) << words | (dataWords - 1);
  final count = (28 + (layout.isCompact ? 0 : 12) - parity) ~/ 4;
  return kModeField.addParity([for (var i = count - 1; i >= 0; i--) (value >> (4 * i)) & 0xF], parity ~/ 4);
}

Iterable<int> _bitsOf(List<int> words, int width) sync* {
  for (final word in words) {
    for (var i = width - 1; i >= 0; i--) {
      yield (word >> i) & 1;
    }
  }
}
