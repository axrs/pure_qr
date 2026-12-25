import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_qr/src/encoder.dart' show utf8ToBytes;
import 'package:pure_qr/src/info.dart';
import 'package:pure_qr/src/ring/text_coder.dart';

/// The largest number of bytes in a text. The length has 14 bits.
const kMaxRingTextLength = 0x3FFF;

/// The words before the content: the mode and the length, and then the checksum.
const kPayloadHeadWords = 4;

/// The form of the content of a code. The index of the value is a part of the format.
enum _Mode {
  /// The bytes with no change.
  bytes,

  /// Groups of 3 digits in 10 bits, as in a QR code.
  digits,

  /// Groups of 2 characters in 11 bits, as in the alphanumeric mode of a QR code.
  capitals,

  /// The result of `compressText`.
  compressed,
}

/// Returns the words for [text], in the form that needs the smallest number of words.
///
/// Returns `null` if they need more than [limit] words.
Uint8List? packText(String text, {required int limit}) {
  final bytes = utf8ToBytes(text);
  if (bytes.length > kMaxRingTextLength) return null;
  final contentLimit = limit - kPayloadHeadWords;
  final forms = [
    if (bytes.length <= contentLimit) (mode: _Mode.bytes, content: bytes),
    if (_digits.pack(text) case final content?) (mode: _Mode.digits, content: content),
    if (_capitals.pack(text) case final content?) (mode: _Mode.capitals, content: content),
    if (compressText(bytes, limit: contentLimit) case final content?) (mode: _Mode.compressed, content: content),
  ].where((form) => form.content.length <= contentLimit);
  if (forms.isEmpty) return null;
  final (:mode, :content) = forms.reduce((a, b) => b.content.length < a.content.length ? b : a);
  final head = mode.index << 14 | bytes.length;
  final check = _checksumOf(head, bytes);
  return .fromList([head >> 8, head & 0xFF, check >> 8, check & 0xFF, ...content]);
}

/// Returns the text of [words], or `null` if the checksum is wrong. The words can have zeros after the content.
String? unpackText(Uint8List words) {
  if (words.length < kPayloadHeadWords) return null;
  final head = words[0] << 8 | words[1];
  final mode = _Mode.values.elementAtOrNull(head >> 14);
  if (mode == null) return null;
  final bytes = _expand(mode, words.sublist(kPayloadHeadWords), length: head & kMaxRingTextLength);
  if (bytes == null || _checksumOf(head, bytes) != words[2] << 8 | words[3]) return null;
  return utf8.decode(bytes, allowMalformed: true);
}

Uint8List? _expand(_Mode mode, Uint8List content, {required int length}) => switch (mode) {
  .bytes => length <= content.length ? content.sublist(0, length) : null,
  .digits => _digits.unpack(content, length: length),
  .capitals => _capitals.unpack(content, length: length),
  .compressed => expandText(content, length: length),
};

const _digits = _CharacterGroups(QrInfo.numericAlphabet, bits: [0, 4, 7, 10]);

const _capitals = _CharacterGroups(QrInfo.alphanumericAlphabet, bits: [0, 6, 11]);

/// A form that writes each group of characters as one number.
final class _CharacterGroups {
  const _CharacterGroups(this.alphabet, {required this.bits});

  /// The permitted characters. The index of a character is its value.
  final String alphabet;

  /// The number of bits for a group of 0, 1, 2 and more characters. The last value is for a full group.
  final List<int> bits;

  int get _groupLength => bits.length - 1;

  /// Returns the bytes for [text], or `null` if the alphabet does not have one of its characters.
  Uint8List? pack(String text) {
    final values = QrInfo.decodeAlphabet(alphabet: alphabet, input: text);
    if (values == null) return null;
    final out = <int>[];
    var (pending, count) = (0, 0);
    for (var i = 0; i < values.length; i += _groupLength) {
      final group = values.skip(i).take(_groupLength);
      pending = (pending & 0xFF) << bits[group.length] | group.fold(0, (sum, value) => sum * alphabet.length + value);
      count += bits[group.length];
      for (; count >= 8; count -= 8) {
        out.add((pending >> (count - 8)) & 0xFF);
      }
    }
    if (count > 0) out.add((pending << (8 - count)) & 0xFF);
    return .fromList(out);
  }

  /// Returns the [length] characters of [content], or `null` if [content] does not have them.
  Uint8List? unpack(Uint8List content, {required int length}) {
    final out = <int>[];
    var (pending, count, next) = (0, 0, 0);
    while (out.length < length) {
      final characters = math.min(_groupLength, length - out.length);
      for (; count < bits[characters]; count += 8) {
        if (next >= content.length) return null;
        pending = (pending & 0xFFFF) << 8 | content[next++];
      }
      count -= bits[characters];
      final group = _charactersOf((pending >> count) & ((1 << bits[characters]) - 1), count: characters);
      if (group == null) return null;
      out.addAll(group);
    }
    return .fromList(out);
  }

  /// Returns the [count] characters of the number [value], or `null` if [value] is too large.
  List<int>? _charactersOf(int value, {required int count}) {
    final characters = List.filled(count, 0);
    var rest = value;
    for (var i = count - 1; i >= 0; i--) {
      characters[i] = alphabet.codeUnitAt(rest % alphabet.length);
      rest ~/= alphabet.length;
    }
    return rest == 0 ? characters : null;
  }
}

/// Returns the CRC-16 of [head] and [bytes], with the polynomial `0x1021`.
///
/// Reed-Solomon can repair a block to wrong words, if the block has too much damage. The checksum finds this.
int _checksumOf(int head, Uint8List bytes) {
  var crc = 0xFFFF;
  for (final byte in [head >> 8, head & 0xFF].followedBy(bytes)) {
    crc ^= byte << 8;
    for (var i = 0; i < 8; i++) {
      crc = crc & 0x8000 == 0 ? crc << 1 : (crc << 1 ^ 0x1021) & 0xFFFF;
    }
  }
  return crc;
}
