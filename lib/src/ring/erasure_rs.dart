import 'dart:typed_data';

import 'package:pure_qr/src/gf.dart';
import 'package:pure_qr/src/gf_tables.dart';
import 'package:pure_qr/src/rs.dart';

/// Repairs [block], whose last [parity] words are the result of [Rs.encode]. Returns `null` if it has too much damage.
///
/// The words at the positions [erasures] are possibly wrong. A wrong word at a known position needs one parity word, and
/// a wrong word at an unknown position needs two. [Rs.decode] does not know such positions, so it always needs two.
Uint8List? repairBlock(Uint8List block, {required int parity, List<int> erasures = const []}) {
  if (erasures.length > parity) return null;
  final syndromes = _syndromesOf(block, parity: parity);
  if (syndromes.every((value) => value == 0)) return .fromList(block);
  final locator = _locatorOf(syndromes, _erasureLocator(block.length, erasures, parity: parity), erasures.length);
  final positions = _positionsOf(locator, length: block.length);
  if (positions == null) return null;
  return _correct(block, positions, syndromes: syndromes, locator: locator);
}

@pragma('vm:prefer-inline')
int _multiply(int a, int b) => a == 0 || b == 0 ? 0 : kGfExp[kGfLog[a] + kGfLog[b]];

/// Returns the values of [block] at the powers of 2. They are all 0 if the block has no errors.
Uint8List _syndromesOf(Uint8List block, {required int parity}) {
  final syndromes = Uint8List(parity);
  for (var power = 0; power < parity; power++) {
    var value = 0;
    for (var i = 0; i < block.length; i++) {
      value = value == 0 ? block[i] : kGfExp[kGfLog[value] + power] ^ block[i];
    }
    syndromes[power] = value;
  }
  return syndromes;
}

/// Returns the polynomial whose roots are the inverses of the locations of [erasures]. The lowest degree is first.
Uint8List _erasureLocator(int length, List<int> erasures, {required int parity}) {
  final locator = Uint8List(parity + 1)..[0] = 1;
  for (final (count, position) in erasures.indexed) {
    final location = kGfExp[length - 1 - position];
    for (var i = count + 1; i > 0; i--) {
      locator[i] ^= _multiply(locator[i - 1], location);
    }
  }
  return locator;
}

/// Adds the unknown errors to the locator of the erasures, with the algorithm of Berlekamp and Massey.
Uint8List _locatorOf(Uint8List syndromes, Uint8List erasureLocator, int erasures) {
  var locator = erasureLocator;
  var helper = Uint8List.fromList(locator);
  var errors = erasures;
  for (var step = erasures + 1; step <= syndromes.length; step++) {
    final difference = _differenceOf(locator, syndromes, step);
    final shifted = Uint8List(helper.length)..setRange(1, helper.length, helper);
    helper = shifted;
    if (difference == 0) continue;
    final previous = locator;
    locator = _addScaled(previous, shifted, factor: difference);
    if (2 * errors > step + erasures - 1) continue;
    errors = step + erasures - errors;
    helper = _addScaled(Uint8List(previous.length), previous, factor: Gf.inv(x: difference));
  }
  return locator;
}

int _differenceOf(Uint8List locator, Uint8List syndromes, int step) {
  var difference = 0;
  for (var i = 0; i < step; i++) {
    difference ^= _multiply(locator[i], syndromes[step - 1 - i]);
  }
  return difference;
}

Uint8List _addScaled(Uint8List base, Uint8List added, {required int factor}) {
  final sum = Uint8List(base.length);
  for (var i = 0; i < base.length; i++) {
    sum[i] = base[i] ^ _multiply(added[i], factor);
  }
  return sum;
}

/// Returns the positions of the errors in a block of [length] words.
///
/// Returns `null` if the number of roots of [locator] is not its degree. Then the block has too many errors.
List<int>? _positionsOf(Uint8List locator, {required int length}) {
  final degree = locator.lastIndexWhere((value) => value != 0);
  final positions = [
    for (var position = 0; position < length; position++)
      if (_valueAt(locator, _inverseLocation(length, position)) == 0) position,
  ];
  return positions.length == degree ? positions : null;
}

/// Returns the logarithm of the inverse of the location of [position].
int _inverseLocation(int length, int position) => (255 - (length - 1 - position)) % 255;

/// Returns the value of [polynomial] at 2 to the power of [power]. The lowest degree is first. The [step] selects the
/// terms: 1 for all, and 2 for each second term.
int _valueAt(Uint8List polynomial, int power, {int first = 0, int step = 1}) {
  var value = 0;
  for (var i = first; i < polynomial.length; i += step) {
    final term = polynomial[i];
    if (term != 0) value ^= kGfExp[(kGfLog[term] + i * power) % 255];
  }
  return value;
}

/// Returns a copy of [block] with the correct words at [positions], with the algorithm of Forney.
Uint8List? _correct(
  Uint8List block,
  List<int> positions, {
  required Uint8List syndromes,
  required Uint8List locator,
}) {
  final evaluator = Uint8List(syndromes.length);
  for (var i = 0; i < evaluator.length; i++) {
    evaluator[i] = _differenceOf(locator, syndromes, i + 1);
  }
  final corrected = Uint8List.fromList(block);
  for (final position in positions) {
    final inverse = _inverseLocation(block.length, position);
    // The terms with an odd degree are the derivative of the locator, multiplied by the inverse of the location.
    final slope = _valueAt(locator, inverse, first: 1, step: 2);
    if (slope == 0) return null;
    corrected[position] ^= _multiply(_valueAt(evaluator, inverse), Gf.inv(x: slope));
  }
  return corrected;
}
