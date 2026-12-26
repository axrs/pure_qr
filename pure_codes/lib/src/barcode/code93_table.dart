/// The characters of a Code 93, in the order of their values. The letters `a` to `d` are the four shift characters.
const kCode93Characters = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ-. \$/+%abcd';

/// The modules of the characters. A bit is 1 for a dark module, and each character has 9 modules.
const _bits = [
  0x114, 0x148, 0x144, 0x142, 0x128, 0x124, 0x122, 0x150, 0x112, 0x10A, 0x1A8, 0x1A4, //
  0x1A2, 0x194, 0x192, 0x18A, 0x168, 0x164, 0x162, 0x134, 0x11A, 0x158, 0x14C, 0x146,
  0x12C, 0x116, 0x1B4, 0x1B2, 0x1AC, 0x1A6, 0x196, 0x19A, 0x16C, 0x166, 0x136, 0x13A,
  0x12E, 0x1D4, 0x1D2, 0x1CA, 0x16E, 0x176, 0x1AE, 0x126, 0x1DA, 0x1D6, 0x132,
];

/// The number of modules of a character.
const kCode93Modules = 9;

/// The widths of the start character. At the end of the code, there is one more bar with one module.
const kCode93Guard = [1, 1, 1, 1, 4, 1];

/// The widths of the 3 bars and the 3 spaces of each character.
final List<List<int>> kCode93Widths = [for (final bits in _bits) _widthsOf(bits)];

List<int> _widthsOf(int bits) {
  final widths = <int>[];
  for (var i = kCode93Modules - 1; i >= 0; i--) {
    final isSame = i < kCode93Modules - 1 && (bits >> i).isOdd == (bits >> (i + 1)).isOdd;
    isSame ? widths.last++ : widths.add(1);
  }
  return widths;
}

/// Returns the check characters for the [values] of a text: first C, and then K.
List<int> code93ChecksOf(List<int> values) {
  final first = _sumOf(values, limit: 20);
  return [
    first,
    _sumOf([...values, first], limit: 15),
  ];
}

/// Returns the sum with the weights 1 to [limit] from the last value to the first, and then 1 again.
int _sumOf(List<int> values, {required int limit}) {
  var sum = 0;
  for (final (i, value) in values.reversed.indexed) {
    sum += value * (i % limit + 1);
  }
  return sum % 47;
}

/// The characters of ASCII that have a shift character before them: the shift, the first letter, and the characters.
final List<({String shift, int letter, int first, int last})> _shifted = [
  (shift: 'b', letter: 0x55, first: 0x00, last: 0x00),
  (shift: 'a', letter: 0x41, first: 0x01, last: 0x1A),
  (shift: 'b', letter: 0x41, first: 0x1B, last: 0x1F),
  (shift: 'c', letter: 0x41, first: 0x21, last: 0x2C),
  (shift: 'c', letter: 0x5A, first: 0x3A, last: 0x3A),
  (shift: 'b', letter: 0x46, first: 0x3B, last: 0x3F),
  (shift: 'b', letter: 0x56, first: 0x40, last: 0x40),
  (shift: 'b', letter: 0x4B, first: 0x5B, last: 0x5F),
  (shift: 'b', letter: 0x57, first: 0x60, last: 0x60),
  (shift: 'd', letter: 0x41, first: 0x61, last: 0x7A),
  (shift: 'b', letter: 0x50, first: 0x7B, last: 0x7F),
];

/// Returns the values of the character [code] of ASCII, or `null` for a character that is not in ASCII.
List<int>? code93ValuesOf(int code) {
  // The letters `a` to `d` in the table are not characters of a text.
  final direct = code >= 0x61 ? -1 : kCode93Characters.indexOf(String.fromCharCode(code));
  if (direct >= 0) return [direct];
  for (final (:shift, :letter, :first, :last) in _shifted) {
    if (code < first || code > last) continue;
    return [shift, String.fromCharCode(letter + code - first)].map(kCode93Characters.indexOf).toList();
  }
  return null;
}

/// Returns the text of [values], or `null` if a shift character does not have a correct letter after it.
String? code93TextOf(List<int> values) {
  final text = StringBuffer();
  String? shift;
  for (final value in values) {
    final character = kCode93Characters[value];
    if (shift == null) {
      value >= 43 ? shift = character : text.write(character);
      continue;
    }
    final code = _codeOf(shift, character.codeUnitAt(0));
    if (code == null) return null;
    text.writeCharCode(code);
    shift = null;
  }
  return shift == null ? '$text' : null;
}

int? _codeOf(String shift, int letter) {
  for (final row in _shifted) {
    final code = row.first + letter - row.letter;
    if (row.shift == shift && code >= row.first && code <= row.last) return code;
  }
  return null;
}
