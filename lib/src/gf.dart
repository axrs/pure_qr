import 'dart:typed_data';

import 'package:pure_qr/src/gf_tables.dart';

/// Galois Field (GF(2^8)) arithmetic for QR code encoding and decoding.
///
/// Follows ISO/IEC 18004:2024 §7.5.2 / Annex A / Annex B.
///
/// This implementation uses a primitive polynomial of 0x11d (x^8 + x^4 + x^3 + x^2 + 1).
class Gf {
  /// Returns α^x in GF(2^8).
  static int exp({required int x}) {
    return kGfExp[x & 0xFF];
  }

  /// Returns the logarithm of x in GF(2^8).
  ///
  /// Throws [ArgumentError] if x is 0.
  static int log({required int x}) {
    if (x == 0) {
      throw ArgumentError('Gf.log: invalid arg=0');
    }
    return kGfLog[x & 0xFF] % 255;
  }

  /// Multiplies two elements in GF(2^8).
  static int mul({required int x, required int y}) {
    if (x == 0 || y == 0) return 0;
    return kGfExp[kGfLog[x & 0xFF] + kGfLog[y & 0xFF]];
  }

  /// Adds (or subtracts) two elements in GF(2^8).
  ///
  /// In GF(2^8), addition and subtraction are both bitwise XOR.
  static int add({required int x, required int y}) => x ^ y;

  /// Returns x^e in GF(2^8).
  static int pow({required int x, required int e}) {
    if (x == 0) return 0;
    // JS implementation: GF.tables.exp[(GF.tables.log[x] * e) % 255]
    // Note: JS % operator can return negative values if the left side is negative.
    // However, e is expected to be non-negative in QR usage.
    return kGfExp[(kGfLog[x & 0xFF] * e) % 255];
  }

  /// Returns the multiplicative inverse of x in GF(2^8).
  ///
  /// Throws [ArgumentError] if x is 0.
  static int inv({required int x}) {
    if (x == 0) {
      throw ArgumentError('Gf.inv: invalid arg=0');
    }
    return kGfExp[255 - kGfLog[x & 0xFF]];
  }

  // Polynomials below are lists of GF(2^8) coefficients ordered from the
  // highest degree to the constant term (index 0 = leading coefficient).

  /// Normalizes polynomial [p] by stripping leading zero coefficients.
  static List<int> polynomial(List<int> p) {
    var last = 0;
    while (last < p.length - 1 && p[last] == 0) {
      last++;
    }
    return last == 0 ? p : p.sublist(last);
  }

  /// Returns the degree of polynomial [p].
  static int degree(List<int> p) => p.length - 1;

  /// Returns the coefficient of the term of the given [degree] in [p],
  /// or 0 if [p] has no such term.
  static int coefficient(List<int> p, int degree) {
    final idx = p.length - 1 - degree;
    return idx < 0 ? 0 : p[idx];
  }

  /// Returns the monomial `coefficient * x^degree` as a polynomial.
  static List<int> monomial(int degree, int coefficient) {
    if (coefficient == 0) return [0];
    final res = List.filled(degree + 1, 0);
    res[0] = coefficient;
    return res;
  }

  /// Multiplies polynomials [a] and [b] in GF(2^8).
  static List<int> mulPoly(List<int> a, List<int> b) {
    if (a.isEmpty || b.isEmpty || a[0] == 0 || b[0] == 0) return [0];
    final res = List.filled(a.length + b.length - 1, 0);
    for (var i = 0; i < a.length; i++) {
      for (var j = 0; j < b.length; j++) {
        res[i + j] = add(
          x: res[i + j],
          y: mul(x: a[i], y: b[j]),
        );
      }
    }
    return res;
  }

  /// Adds polynomials [a] and [b] in GF(2^8) (coefficient-wise XOR).
  static List<int> addPoly(List<int> a, List<int> b) {
    if (a.isEmpty || a[0] == 0) return b;
    if (b.isEmpty || b[0] == 0) return a;
    final larger = a.length >= b.length ? a : b;
    final smaller = a.length >= b.length ? b : a;
    final res = List.filled(larger.length, 0);
    final diff = larger.length - smaller.length;
    for (var i = 0; i < diff; i++) {
      res[i] = larger[i];
    }
    for (var i = diff; i < larger.length; i++) {
      res[i] = add(x: smaller[i - diff], y: larger[i]);
    }
    return polynomial(res);
  }

  /// Multiplies every coefficient of polynomial [a] by [scalar] in GF(2^8).
  static List<int> mulPolyScalar(List<int> a, int scalar) {
    if (scalar == 0) return [0];
    if (scalar == 1) return a;
    return a.map((i) => mul(x: i, y: scalar)).toList();
  }

  /// Multiplies polynomial [p] by the monomial `coefficient * x^degree`.
  static List<int> mulPolyMonomial(List<int> p, int degree, int coefficient) {
    if (coefficient == 0) return [0];
    final res = List.filled(p.length + degree, 0);
    for (var i = 0; i < p.length; i++) {
      res[i] = mul(x: p[i], y: coefficient);
    }
    return res;
  }

  /// Returns the Reed-Solomon generator polynomial of the given [degree]:
  /// the product of `(x - α^i)` for `i` in `0..degree-1`.
  static List<int> divisorPoly({required int degree}) {
    var g = [1];
    for (var i = 0; i < degree; i++) {
      g = mulPoly(g, [1, pow(x: 2, e: i)]);
    }
    return g;
  }

  /// Returns the remainder of dividing polynomial [data] by [divisor],
  /// i.e. the Reed-Solomon error correction codewords.
  static List<int> remainderPoly(List<int> data, List<int> divisor) {
    final out = List.of(data);
    for (var i = 0; i < data.length - divisor.length + 1; i++) {
      final elm = out[i];
      if (elm == 0) continue;
      for (var j = 1; j < divisor.length; j++) {
        if (divisor[j] != 0) {
          out[i + j] = add(
            x: out[i + j],
            y: mul(x: divisor[j], y: elm),
          );
        }
      }
    }
    return out.sublist(data.length - divisor.length + 1);
  }

  /// Evaluates polynomial [poly] at point [a] using Horner's method.
  static int evalPoly(List<int> poly, int a) {
    if (a == 0) return coefficient(poly, 0);
    var res = poly[0];
    for (var i = 1; i < poly.length; i++) {
      res = add(
        x: mul(x: a, y: res),
        y: poly[i],
      );
    }
    return res;
  }

  /// Runs the extended Euclidean algorithm on polynomials [a] and [b]
  /// until the remainder degree drops below `R / 2`.
  ///
  /// Returns the normalized `[errorLocator, errorEvaluator]` polynomials
  /// used for Reed-Solomon error correction. Throws an [Exception] if the
  /// algorithm fails to converge.
  static List<List<int>> euclidian(List<int> a, List<int> b, int R) {
    var (rLast, r) = degree(a) < degree(b) ? (b, a) : (a, b);
    var (tLast, t) = (const [0], const [1]);
    while (2 * degree(r) >= R) {
      final (:quotient, :remainder) = _divide(rLast, r);
      if (degree(remainder) >= degree(r)) throw Exception('Division failed');
      (tLast, t) = (t, addPoly(mulPoly(quotient, t), tLast));
      (rLast, r) = (r, remainder);
    }

    final sigmaTildeAtZero = coefficient(t, 0);
    if (sigmaTildeAtZero == 0) throw Exception('sigmaTilde(0) was zero');
    final inverse = inv(x: sigmaTildeAtZero);
    return [mulPolyScalar(t, inverse), mulPolyScalar(r, inverse)];
  }

  static ({List<int> quotient, List<int> remainder}) _divide(List<int> dividend, List<int> divisor) {
    if (divisor[0] == 0) throw Exception('rLast[0] === 0');
    final inverse = inv(x: divisor[0]);
    var quotient = const [0];
    var remainder = dividend;
    while (degree(remainder) >= degree(divisor) && remainder[0] != 0) {
      final difference = degree(remainder) - degree(divisor);
      final scale = mul(x: remainder[0], y: inverse);
      quotient = addPoly(quotient, monomial(difference, scale));
      remainder = addPoly(remainder, mulPolyMonomial(divisor, difference, scale));
    }
    return (quotient: quotient, remainder: remainder);
  }
}

/// Convenience alias matching the reference implementation's `Uint8Array`.
extension Uint8Array on Uint8List {
  /// Creates a [Uint8List] from [list]; mirrors [Uint8List.fromList].
  static Uint8List fromList(List<int> list) => .fromList(list);
}
