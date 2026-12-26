/// The widths of the finder patterns of a GS1 DataBar Omnidirectional.
const kDataBarFinders = [
  [3, 8, 2, 1, 1],
  [3, 5, 5, 1, 1],
  [3, 3, 7, 1, 1],
  [3, 1, 9, 1, 1],
  [2, 7, 4, 1, 1],
  [2, 5, 6, 1, 1],
  [2, 3, 8, 1, 1],
  [1, 5, 7, 1, 1],
  [1, 3, 9, 1, 1],
];

/// The widths of the finder patterns A to F of a GS1 DataBar Expanded.
const kExpandedFinders = [
  [1, 8, 4, 1, 1],
  [3, 6, 4, 1, 1],
  [3, 4, 6, 1, 1],
  [3, 2, 8, 1, 1],
  [2, 6, 5, 1, 1],
  [2, 2, 9, 1, 1],
];

/// The finder patterns of a GS1 DataBar Expanded, for 2 to 11 of them.
const kExpandedSequences = [
  [0, 0],
  [0, 1, 1],
  [0, 2, 1, 3],
  [0, 4, 1, 3, 2],
  [0, 4, 1, 3, 3, 5],
  [0, 4, 1, 3, 4, 5, 5],
  [0, 0, 1, 1, 2, 2, 3, 3],
  [0, 0, 1, 1, 2, 2, 3, 4, 4],
  [0, 0, 1, 1, 2, 2, 3, 4, 5, 5],
  [0, 0, 1, 1, 2, 3, 3, 4, 4, 5, 5],
];

/// The number of modules of a finder pattern.
const kDataBarFinderModules = 15;

/// The number of modules of the characters: next to the ends and in the middle of an Omnidirectional, and in an Expanded.
const kDataBarOutsideModules = 16;

/// See [kDataBarOutsideModules].
const kDataBarInsideModules = 15;

/// See [kDataBarOutsideModules].
const kExpandedModules = 17;

/// The largest width of the first element of some characters. It is the element with the largest distance from the finder.
const _firstWidest = 4;

/// The widths of the characters at the ends of an Omnidirectional. The position in the list is the value.
///
/// The first element is the one with the largest distance from the finder pattern. The same is true for the other lists.
final List<List<int>> kDataBarOutside = [
  for (final (group, widest) in const [8, 6, 4, 3, 1].indexed)
    ..._charactersOf(
      _widthsOf(12 - 2 * group, widest: widest),
      _widthsOf(4 + 2 * group, widest: 9 - widest, needsThin: true),
    ),
];

/// The widths of the characters in the middle of an Omnidirectional.
final List<List<int>> kDataBarInside = [
  for (final (group, widest) in const [2, 4, 6, 8].indexed)
    ..._charactersOf(
      _widthsOf(5 + 2 * group, widest: widest, needsThin: true, firstWidest: _firstWidest),
      _widthsOf(10 - 2 * group, widest: 9 - widest),
      isOddFirst: false,
    ),
];

/// The widths of the characters of an Expanded.
final List<List<int>> kExpandedCharacters = [
  for (final (group, widest) in const [7, 5, 4, 3, 1].indexed)
    ..._charactersOf(
      _widthsOf(12 - 2 * group, widest: widest, needsThin: true, firstWidest: _firstWidest),
      _widthsOf(5 + 2 * group, widest: 9 - widest),
    ),
];

/// Returns each group of 4 widths with the sum [modules], in the order of the standard.
///
/// No width is more than [widest], and the first one is not more than [firstWidest]. If [needsThin] is `true`, one of the widths or more is 1.
List<List<int>> _widthsOf(
  int modules, {
  required int widest,
  bool needsThin = false,
  int firstWidest = 8,
}) => [
  for (var a = 1; a <= widest && a <= firstWidest; a++)
    for (var b = 1; b <= widest; b++)
      for (var c = 1; c <= widest; c++)
        if (modules - a - b - c case final d when d >= 1 && d <= widest)
          if (!needsThin || a == 1 || b == 1 || c == 1 || d == 1) [a, b, c, d],
];

/// Returns the characters with the elements 1, 3, 5 and 7 from [odd], and the others from [even].
///
/// The list that the loop goes through slowly is [odd] if [isOddFirst] is `true`.
Iterable<List<int>> _charactersOf(List<List<int>> odd, List<List<int>> even, {bool isOddFirst = true}) sync* {
  for (final slow in isOddFirst ? odd : even) {
    for (final fast in isOddFirst ? even : odd) {
      final (first, second) = isOddFirst ? (slow, fast) : (fast, slow);
      yield [
        for (var i = 0; i < 4; i++) ...[first[i], second[i]],
      ];
    }
  }
}

/// Returns the sum of the [widths], each with a weight that is a power of 3. The first weight is 3 to the power [start].
int dataBarSumOf(List<int> widths, {required int start, required int modulus}) {
  var weight = 1;
  for (var i = 0; i < start; i++) {
    weight = weight * 3 % modulus;
  }
  var sum = 0;
  for (final width in widths) {
    sum = (sum + weight * width) % modulus;
    weight = weight * 3 % modulus;
  }
  return sum;
}
