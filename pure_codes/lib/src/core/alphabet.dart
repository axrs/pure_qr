import 'dart:typed_data';

/// The digits.
const kNumericAlphabet = '0123456789';

/// The digits, the capitals, and the other characters of the alphanumeric mode of ISO/IEC 18004.
const kAlphanumericAlphabet = r'0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ $%*+-./:';

/// Returns the position in [alphabet] of each character of [text]. Returns `null` if a character is not in it.
List<int>? indexesIn(String alphabet, String text) {
  final indexes = Uint8List(text.length);
  for (var i = 0; i < text.length; i++) {
    final index = alphabet.indexOf(text[i]);
    if (index < 0) return null;
    indexes[i] = index;
  }
  return indexes;
}
