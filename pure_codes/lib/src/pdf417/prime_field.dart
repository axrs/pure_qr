import 'dart:math' as math;

/// The number of values. The arithmetic is modulo this prime number.
const _size = 929;

/// The powers of 3 are all the values that are not 0.
const _root = 3;

final List<int> _powers = _powersOf(_root);

List<int> _powersOf(int root) {
  final powers = [1];
  while (powers.length < _size - 1) {
    powers.add(powers.last * root % _size);
  }
  return powers;
}

final List<int> _logarithms = () {
  final logarithms = List.filled(_size, 0);
  for (final (i, power) in _powers.indexed) {
    logarithms[power] = i;
  }
  return logarithms;
}();

int _power(int exponent) => _powers[exponent % (_size - 1)];

int _inverse(int value) => _power(_size - 1 - _logarithms[value]);

/// Returns the [count] words for the error correction of [data], as the standard of PDF417 gives them.
///
/// The words are the coefficients of a polynomial. With the result after the data, its value is 0 for the powers 1 to
/// [count] of 3.
List<int> parityOf(List<int> data, int count) {
  var generator = [1];
  for (var i = 1; i <= count; i++) {
    generator = _multiply(generator, [1, _size - _power(i)]);
  }
  final rest = [...data, ...List.filled(count, 0)];
  for (var i = 0; i < data.length; i++) {
    final factor = rest[i];
    for (var k = 0; k < generator.length; k++) {
      rest[i + k] = (rest[i + k] - factor * generator[k]) % _size;
    }
  }
  return [for (final value in rest.skip(data.length)) (_size - value) % _size];
}

List<int> _multiply(List<int> a, List<int> b) {
  final product = List.filled(a.length + b.length - 1, 0);
  for (var i = 0; i < a.length; i++) {
    for (var k = 0; k < b.length; k++) {
      product[i + k] = (product[i + k] + a[i] * b[k]) % _size;
    }
  }
  return product;
}

/// Returns the value of a polynomial, with the coefficient of the smallest power first.
int _valueAt(List<int> polynomial, int x) {
  var value = 0;
  for (var i = polynomial.length - 1; i >= 0; i--) {
    value = (value * x + polynomial[i]) % _size;
  }
  return value;
}

/// Returns [words] without errors, or `null` if there is too much damage. The last [count] words are the parity.
///
/// A word that is `null` is damaged, and its position is known. It needs one parity word, and a wrong word needs two. Two
/// parity words must stay for the check. Without them, damage can give a wrong text.
List<int>? repairWords(List<int?> words, int count) {
  final missing = [
    for (final (i, word) in words.indexed)
      if (word == null) words.length - 1 - i,
  ];
  final spare = math.min(2, count ~/ 2);
  if (missing.length > count - spare) return null;
  final result = [for (final word in words) word ?? 0];
  final syndromes = _syndromesOf(result, count);
  if (syndromes.every((value) => value == 0)) return result;
  final (:locator, :errors) = _locatorOf(syndromes, missing);
  if (2 * errors - missing.length > count - spare) return null;
  return _corrected(result, syndromes, locator: locator, errors: errors);
}

/// Returns [words] with the correct values at the zeros of [locator], or `null` if this is not possible.
List<int>? _corrected(List<int> words, List<int> syndromes, {required List<int> locator, required int errors}) {
  final positions = [
    for (var i = 0; i < words.length; i++)
      if (_valueAt(locator, _power(_size - 1 - i)) == 0) i,
  ];
  if (positions.length != errors) return null;
  final values = _multiply(syndromes, locator).sublist(0, syndromes.length);
  final slope = [for (var i = 1; i < locator.length; i++) i * locator[i] % _size];
  final result = [...words];
  for (final position in positions) {
    final x = _power(_size - 1 - position);
    final below = _valueAt(slope, x);
    if (below == 0) return null;
    final i = words.length - 1 - position;
    result[i] = (result[i] + _valueAt(values, x) * _inverse(below)) % _size;
  }
  return _syndromesOf(result, syndromes.length).every((value) => value == 0) ? result : null;
}

List<int> _syndromesOf(List<int> words, int count) {
  final lowFirst = words.reversed.toList();
  return [for (var i = 1; i <= count; i++) _valueAt(lowFirst, _power(i))];
}

/// Returns the polynomial whose zeros give the positions of the errors, with the algorithm of Berlekamp and Massey.
///
/// The positions in [missing] are known. The number of `errors` includes them.
({List<int> locator, int errors}) _locatorOf(List<int> syndromes, List<int> missing) {
  var locator = [1];
  for (final position in missing) {
    locator = _multiply(locator, [1, _size - _power(position)]);
  }
  var before = locator;
  var errors = missing.length;
  for (var i = missing.length; i < syndromes.length; i++) {
    final difference = _differenceAt(i, locator, syndromes);
    before = [0, ...before];
    if (difference == 0) continue;
    final next = _subtract(locator, before, difference);
    if (2 * errors <= i + missing.length) {
      final factor = _inverse(difference);
      before = [for (final value in locator) value * factor % _size];
      errors = i + 1 + missing.length - errors;
    }
    locator = next;
  }
  return (locator: locator, errors: errors);
}

/// Returns how much the syndrome [i] is different from the one that [locator] gives.
int _differenceAt(int i, List<int> locator, List<int> syndromes) {
  var difference = 0;
  for (var k = 0; k < locator.length && k <= i; k++) {
    difference = (difference + locator[k] * syndromes[i - k]) % _size;
  }
  return difference;
}

List<int> _subtract(List<int> a, List<int> b, int factor) => [
  for (var i = 0; i < math.max(a.length, b.length); i++)
    ((i < a.length ? a[i] : 0) - factor * (i < b.length ? b[i] : 0)) % _size,
];
