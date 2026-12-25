import 'package:pure_codes/src/core/word_field.dart';

/// Repairs [words], whose last [parity] words are for the error correction. Returns `null` if there is too much damage.
///
/// The polynomials in this file have the lowest degree first.
List<int>? repairWords(WordField field, List<int> words, {required int parity}) {
  final syndromes = _syndromesOf(field, words, parity);
  if (syndromes.every((value) => value == 0)) return [...words];
  final locator = _locatorOf(field, syndromes);
  final degree = locator.length - 1;
  if (2 * degree > parity) return null;
  final last = words.length - 1;
  final positions = [
    for (var i = 0; i <= last; i++)
      if (_valueAt(field, locator, _inverseOf(field, last - i)) == 0) i,
  ];
  if (positions.length != degree) return null;
  final evaluator = [for (var i = 0; i < degree; i++) _termOf(field, (locator, syndromes), i)];
  final repaired = [...words];
  for (final position in positions) {
    final inverse = _inverseOf(field, last - position);
    final slope = _valueAt(field, [for (var i = 1; i <= degree; i++) i.isOdd ? locator[i] : 0], inverse);
    if (slope == 0) return null;
    repaired[position] ^= field.divide(_valueAt(field, evaluator, inverse), slope);
  }
  return _syndromesOf(field, repaired, parity).every((value) => value == 0) ? repaired : null;
}

/// Returns the exponent of the inverse of 2 to the power of [exponent].
int _inverseOf(WordField field, int exponent) => (field.order - exponent % field.order) % field.order;

List<int> _syndromesOf(WordField field, List<int> words, int parity) => [
  for (var i = 1; i <= parity; i++) words.fold(0, (value, word) => field.multiply(value, field.power(i)) ^ word),
];

/// Returns the value of [polynomial] at 2 to the power of [exponent].
int _valueAt(WordField field, List<int> polynomial, int exponent) {
  final x = field.power(exponent);
  var value = 0;
  for (var i = polynomial.length - 1; i >= 0; i--) {
    value = field.multiply(value, x) ^ polynomial[i];
  }
  return value;
}

/// Returns the term with the degree [i] of the product of two [factors].
int _termOf(WordField field, (List<int>, List<int>) factors, int i) {
  final (a, b) = factors;
  var term = 0;
  for (var k = 0; k <= i && k < a.length; k++) {
    term ^= field.multiply(a[k], b[i - k]);
  }
  return term;
}

/// Returns the polynomial whose roots give the positions of the errors, with the algorithm of Berlekamp and Massey.
List<int> _locatorOf(WordField field, List<int> syndromes) {
  var (locator, helper) = ([1], [1]);
  var (errors, lastDifference) = (0, 1);
  for (var step = 0; step < syndromes.length; step++) {
    helper = [0, ...helper];
    final difference = _termOf(field, (locator, syndromes), step);
    if (difference == 0) continue;
    final factor = field.divide(difference, lastDifference);
    final previous = locator;
    final length = previous.length > helper.length ? previous.length : helper.length;
    locator = [
      for (var i = 0; i < length; i++)
        (i < previous.length ? previous[i] : 0) ^ (i < helper.length ? field.multiply(helper[i], factor) : 0),
    ];
    if (2 * errors > step) continue;
    (errors, helper, lastDifference) = (step + 1 - errors, previous, difference);
  }
  final end = locator.lastIndexWhere((value) => value != 0) + 1;
  return locator.sublist(0, end);
}
