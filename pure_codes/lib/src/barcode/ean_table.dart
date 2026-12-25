/// The widths of the elements of each digit in the left half of an EAN-13, in the set A of the standard ISO/IEC 15420.
/// The first element is a space.
///
/// In the right half, the widths are the same, but the first element is a bar. The set B has them in reverse order.
const kEanWidths = [
  [3, 2, 1, 1], [2, 2, 2, 1], [2, 1, 2, 2], [1, 4, 1, 1], [1, 1, 3, 2], //
  [1, 2, 3, 1], [1, 1, 1, 4], [1, 3, 1, 2], [1, 2, 1, 3], [3, 1, 1, 2],
];

/// The sets of the 6 left digits of an EAN-13 for each first digit. The first digit has no bars of its own.
const kEan13Sets = [
  'AAAAAA', 'AABABB', 'AABBAB', 'AABBBA', 'ABAABB', //
  'ABBAAB', 'ABBBAA', 'ABABAB', 'ABABBA', 'ABBABA',
];

/// The sets of the 6 digits of a UPC-E that starts with 0, for each check digit. A code that starts with 1 has the
/// opposite sets.
const kUpcESets = [
  'BBBAAA', 'BBABAA', 'BBAABA', 'BBAAAB', 'BABBAA', //
  'BAABBA', 'BAAABB', 'BABABA', 'BABAAB', 'BAABAB',
];

/// Returns [sets] with A for each B, and B for each A.
String oppositeSets(String sets) => sets.split('').map((set) => set == 'A' ? 'B' : 'A').join();

/// Returns the check digit for the other [digits] of an EAN or UPC code.
int eanCheckOf(String digits) {
  var sum = 0;
  for (var i = 0; i < digits.length; i++) {
    final isOdd = (digits.length - i).isOdd;
    sum += (digits.codeUnitAt(i) - 0x30) * (isOdd ? 3 : 1);
  }
  return (10 - sum % 10) % 10;
}

/// Returns the first 11 digits of the UPC-A for the first 7 [digits] of a UPC-E.
String upcADigitsOf(String digits) {
  final (start, body, last) = (digits[0], digits.substring(1, 6), digits[6]);
  return switch (last) {
    '0' || '1' || '2' => '$start${body.substring(0, 2)}${last}0000${body.substring(2)}',
    '3' => '$start${body.substring(0, 3)}00000${body.substring(3)}',
    '4' => '$start${body.substring(0, 4)}00000${body.substring(4)}',
    _ => '$start${body}0000$last',
  };
}
