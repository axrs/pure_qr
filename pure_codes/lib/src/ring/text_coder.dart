import 'dart:typed_data';

import 'package:pure_codes/src/ring/text_model.dart';

/// Returns [bytes] in a compressed form, or `null` if it needs more than [limit] bytes.
///
/// The function gives each bit to an arithmetic coder, with its probability from a [TextModel].
Uint8List? compressText(List<int> bytes, {required int limit}) {
  final model = TextModel();
  var range = _fullRange;
  final out = <int>[];
  for (final byte in bytes) {
    for (var shift = 7; shift >= 0; shift--) {
      final bit = (byte >> shift) & 1;
      range = range.take(bit, range.middleOf(model.predict()));
      model.update(bit);
      for (; range.hasFixedByte; range = range.shifted) {
        out.add(range.high >> 24);
      }
    }
    if (out.length > limit) return null;
  }
  // The decoder reads zeros after the end. One byte is sufficient for a value in the range, and none for the value 0.
  if (range.low > 0) out.add((range.low >> 24) + 1);
  return out.length > limit ? null : .fromList(out);
}

/// Returns the [length] bytes that [compressText] compressed. After the end of [data], the function reads zeros.
Uint8List expandText(Uint8List data, {required int length}) {
  final model = TextModel();
  var range = _fullRange;
  final out = Uint8List(length);
  int byteAt(int index) => index < data.length ? data[index] : 0;
  var next = 4;
  var value = byteAt(0) << 24 | byteAt(1) << 16 | byteAt(2) << 8 | byteAt(3);
  for (var i = 0; i < length * 8; i++) {
    final middle = range.middleOf(model.predict());
    final bit = value <= middle ? 1 : 0;
    range = range.take(bit, middle);
    model.update(bit);
    out[i >> 3] = out[i >> 3] << 1 & 0xFF | bit;
    for (; range.hasFixedByte; range = range.shifted) {
      value = (value << 8 & 0xFFFFFFFF) | byteAt(next++);
    }
  }
  return out;
}

const _fullRange = _Range(0, 0xFFFFFFFF);

/// The range of the values that the arithmetic coder can still write.
final class _Range {
  const _Range(this.low, this.high);

  final int low;
  final int high;

  /// Returns the last value for a bit that is 1, when it has the [probability] from 1 to 4095.
  int middleOf(int probability) {
    final width = high - low;
    return low + (width >> kProbabilityBits) * probability + ((width & 0xFFF) * probability >> kProbabilityBits);
  }

  /// Returns the part of the range for [bit].
  _Range take(int bit, int middle) => bit == 1 ? .new(low, middle) : .new(middle + 1, high);

  /// `true` if all the values of the range have the same first byte.
  bool get hasFixedByte => (low ^ high) & 0xFF000000 == 0;

  /// The range without the first byte.
  _Range get shifted => .new(low << 8 & 0xFFFFFFFF, (high << 8 & 0xFFFFFFFF) | 0xFF);
}
