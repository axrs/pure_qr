import 'dart:typed_data';

import 'package:pure_qr/src/debug.dart';
import 'package:pure_qr/src/gf.dart';
import 'package:pure_qr/src/gf_tables.dart';

/// Reed-Solomon encoder/decoder over GF(2^8)
/// (ISO/IEC 18004:2024 §7.5.2 / Annex B).
class Rs {
  /// Creates a Reed-Solomon codec producing [eccWords] error correction
  /// codewords per block.
  const Rs({required this.eccWords});

  /// Number of error correction codewords per block.
  final int eccWords;

  /// Returns the [eccWords] error correction codewords for the data
  /// block [from].
  Uint8List encode(Uint8List from) {
    final divisor = _divisorLogs[eccWords] ??= _logsOf(Gf.divisorPoly(degree: eccWords));
    final exp = kGfExp;
    // This is the remainder of a polynomial division. The buffer moves to the right, and not its contents to the left.
    final buffer = Uint8List(from.length + eccWords)..setAll(0, from);
    for (var i = 0; i < from.length; i++) {
      final lead = buffer[i];
      if (lead == 0) continue;
      final leadLog = kGfLog[lead];
      for (var j = 0; j < divisor.length; j++) {
        buffer[i + 1 + j] ^= exp[leadLog + divisor[j]];
      }
    }
    return buffer.sublist(from.length);
  }

  /// The logarithms of the divisor for each number of error correction codewords, without the first coefficient.
  static final Map<int, Uint8List> _divisorLogs = {};

  static Uint8List _logsOf(List<int> divisor) => .fromList([
    // A coefficient of a divisor is never 0, so it always has a logarithm.
    for (final coefficient in divisor.skip(1)) Gf.log(x: coefficient),
  ]);

  /// Corrects errors in the codeword block [to] (data followed by error
  /// correction bytes) and returns the corrected copy.
  ///
  /// Throws an [Exception] if there are more errors than the code can
  /// correct.
  Uint8List decode(Uint8List to) {
    qrLog(() => 'Rs.decode(eccWords: $eccWords, length: ${to.length})');
    final corrected = Uint8List.fromList(to);
    final syndrome = _syndromeOf(to);
    if (syndrome.every((value) => value == 0)) return corrected;

    final [locator, evaluator] = Gf.euclidian(Gf.monomial(eccWords, 1), Gf.polynomial(syndrome), eccWords);
    final locations = _locate(locator);
    qrLog(() => 'Rs.decode: correcting ${locations.length} errors');
    for (final location in locations) {
      final position = corrected.length - 1 - Gf.log(x: location);
      if (position < 0) throw Exception('RS.decode: invalid error location');
      corrected[position] ^= _errorAt(location, locations, evaluator);
    }
    return corrected;
  }

  /// Returns the values of [block] at the powers of 2, from the highest power to the lowest. They are all 0 if the block
  /// has no errors.
  List<int> _syndromeOf(Uint8List block) => [
    for (var power = eccWords - 1; power >= 0; power--) _valueAt(power, block),
  ];

  /// Returns the value of the polynomial [block] at `2^power`.
  ///
  /// This is the same as `Gf.evalPoly`. But it reads the logarithms directly, because each decode calls it for each code
  /// word and each power.
  static int _valueAt(int power, Uint8List block) {
    final exp = kGfExp;
    final log = kGfLog;
    var value = 0;
    for (var i = 0; i < block.length; i++) {
      value = value == 0 ? block[i] : exp[log[value] + power] ^ block[i];
    }
    return value;
  }

  /// Returns the location of each error: the inverses of the roots of [locator].
  static List<int> _locate(List<int> locator) {
    final count = Gf.degree(locator);
    final roots = Iterable.generate(255, (i) => i + 1).where((value) => Gf.evalPoly(locator, value) == 0);
    final locations = [for (final root in roots.take(count)) Gf.inv(x: root)];
    if (locations.length != count) throw Exception('RS.decode: invalid errors number');
    return locations;
  }

  /// Returns the difference between the wrong value and the correct value at [location], with the algorithm of Forney.
  static int _errorAt(int location, List<int> locations, List<int> evaluator) {
    final inverse = Gf.inv(x: location);
    final denominator = locations
        .where((other) => other != location)
        .fold(
          1,
          (product, other) => Gf.mul(
            x: product,
            y: 1 ^ Gf.mul(x: other, y: inverse),
          ),
        );
    return Gf.mul(
      x: Gf.evalPoly(evaluator, inverse),
      y: Gf.inv(x: denominator),
    );
  }
}
