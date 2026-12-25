import 'dart:convert';

/// The number of the character set UTF-8.
const kUtf8Set = 26;

/// The character for the function FNC1, as in GS1 data.
const kFnc1 = 0x1D;

/// A part of a text: the bytes of some characters, or the number of the character set of the next characters.
///
/// A part with no bytes and no number is an error.
typedef TextPart = ({List<int> bytes, int? characterSet});

/// The part that shows that the data is not correct.
const TextPart kErrorPart = (bytes: [], characterSet: null);

/// Returns a part with [bytes].
TextPart partOf(List<int> bytes) => (bytes: bytes, characterSet: null);

/// Returns the text of all the [parts], or `null` if one of them is an error.
String? joinParts(Iterable<TextPart> parts) {
  final texts = <String>[];
  final bytes = <int>[];
  int? characterSet;
  for (final part in parts) {
    if (part.characterSet case final next?) {
      texts.add(_decode(bytes, characterSet));
      bytes.clear();
      characterSet = next;
    } else if (part.bytes.isEmpty) {
      return null;
    }
    bytes.addAll(part.bytes);
  }
  return [...texts, _decode(bytes, characterSet)].join();
}

/// Returns the text of [bytes].
///
/// Many encoders write UTF-8 and do not say so. A text in Latin-1 is almost never correct UTF-8.
String _decode(List<int> bytes, int? characterSet) {
  if (characterSet == kUtf8Set) return utf8.decode(bytes, allowMalformed: true);
  try {
    return utf8.decode(bytes);
  } on FormatException {
    return latin1.decode(bytes);
  }
}
