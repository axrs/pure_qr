import 'package:pure_codes/src/maxicode/maxi_code_sets.dart';

/// The information for the transport of a parcel, in the middle of a MaxiCode.
///
/// A scanner can read this information also if the outer part of the code has too much damage for the text.
final class MaxiCodeCarrier {
  /// Creates the information.
  const MaxiCodeCarrier({required this.postalCode, required this.country, required this.service});

  /// The postal code: 9 digits or less, or 6 or less capitals, digits, spaces and punctuation marks.
  final String postalCode;

  /// The number of the country from ISO 3166, for example 840 for the United States. It is from 0 to 999.
  final int country;

  /// The kind of service, from 0 to 999. The transport company gives the numbers.
  final int service;

  @override
  bool operator ==(Object other) =>
      other is MaxiCodeCarrier &&
      other.postalCode == postalCode &&
      other.country == country &&
      other.service == service;

  @override
  int get hashCode => Object.hash(postalCode, country, service);

  @override
  String toString() => 'MaxiCodeCarrier($postalCode, country: $country, service: $service)';
}

/// The positions of the bits in the first 10 words, from the bit 1. The first position has the largest bit.
const _countryBits = [53, 54, 43, 44, 45, 46, 47, 48, 37, 38];
const _serviceBits = [55, 56, 57, 58, 59, 60, 49, 50, 51, 52];
const _lengthBits = [39, 40, 41, 42, 31, 32];

/// The bits of a postal code with digits.
const _digitBits = [
  ...[33, 34, 35, 36, 25, 26, 27, 28, 29, 30, 19, 20, 21, 22, 23, 24],
  ...[13, 14, 15, 16, 17, 18, 7, 8, 9, 10, 11, 12, 1, 2],
];

/// The bits of a postal code with 6 characters, with 6 bits for each character.
const _letterBits = [..._lengthBits, ..._digitBits];

/// The number of characters of a postal code with letters.
const _letterCount = 6;

/// The number of words of the inner part with data.
const _words = 10;

/// Returns the first 10 words for the [carrier], or `null` if a value is not permitted.
List<int>? wordsOfCarrier(MaxiCodeCarrier carrier) {
  final MaxiCodeCarrier(:postalCode, :country, :service) = carrier;
  if (country < 0 || country > 999 || service < 0 || service > 999) return null;
  final words = List.filled(_words, 0);
  if (RegExp(r'^\d{1,9}$').hasMatch(postalCode)) {
    words.first = 2;
    _write(words, _lengthBits, postalCode.length);
    _write(words, _digitBits, int.parse(postalCode));
  } else {
    final values = [for (final unit in postalCode.padRight(_letterCount).codeUnits) ?kMaxiValues.first[unit]];
    if (postalCode.isEmpty || values.length != _letterCount || postalCode.length > _letterCount) return null;
    words.first = 3;
    for (final (i, value) in values.indexed) {
      _write(words, _letterBits.sublist(6 * i, 6 * i + 6), value);
    }
  }
  _write(words, _countryBits, country);
  _write(words, _serviceBits, service);
  return words;
}

/// Returns the information in the first 10 [words], or `null` if it is not correct.
MaxiCodeCarrier? carrierOf(List<int> words, {required bool hasLetters}) {
  final (country, service) = (_read(words, _countryBits), _read(words, _serviceBits));
  if (country > 999 || service > 999) return null;
  final postalCode = hasLetters ? _lettersOf(words) : _digitsOf(words);
  return postalCode == null ? null : MaxiCodeCarrier(postalCode: postalCode, country: country, service: service);
}

String? _digitsOf(List<int> words) {
  final digits = '${_read(words, _digitBits)}'.padLeft(_read(words, _lengthBits), '0');
  return digits.length > 9 ? null : digits;
}

String? _lettersOf(List<int> words) {
  final characters = [
    for (var i = 0; i < _letterBits.length; i += 6) kMaxiSets.first[_read(words, _letterBits.sublist(i, i + 6))],
  ];
  return characters.any((character) => character > 255) ? null : String.fromCharCodes(characters).trimRight();
}

void _write(List<int> words, List<int> bits, int value) {
  for (final (i, bit) in bits.indexed) {
    if ((value >> (bits.length - 1 - i)).isOdd) words[(bit - 1) ~/ 6] |= 32 >> (bit - 1) % 6;
  }
}

int _read(List<int> words, List<int> bits) => bits.fold(
  0,
  (value, bit) => value * 2 + ((words[(bit - 1) ~/ 6] >> (5 - (bit - 1) % 6)) & 1),
);
