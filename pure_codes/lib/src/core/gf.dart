import 'package:pure_codes/src/core/gf_tables.dart';

/// Galois Field (GF(2^8)) arithmetic for Reed-Solomon codes.
///
/// Follows ISO/IEC 18004:2024 §7.5.2 / Annex A / Annex B.
///
/// This implementation uses a primitive polynomial of 0x11d (x^8 + x^4 + x^3 + x^2 + 1).
class Gf {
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
    return kGfExp[(kGfLog[x & 0xFF] * e) % 255];
  }

  /// Returns the multiplicative inverse of x in GF(2^8).
  ///
  /// Do not give 0. The inverse of 0 does not exist, so the result then has no meaning.
  static int inv({required int x}) => kGfExp[255 - kGfLog[x & 0xFF]];

  // Polynomials below are lists of GF(2^8) coefficients ordered from the
  // highest degree to the constant term (index 0 = leading coefficient).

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
}
