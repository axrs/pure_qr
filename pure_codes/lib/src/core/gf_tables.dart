import 'dart:typed_data';

// Dart builds each table on its first use. Do not build them in an `assert`, because a release build removes it.

/// The powers of 2 in GF(2^8).
///
/// The powers repeat after 255. The second period gives the power for the sum of two logarithms with no modulo.
final Uint8List kGfExp = _buildExp();

/// The logarithm of each element of GF(2^8), for the base 2. The logarithm of 1 is 255 here, which is equal to 0. The
/// element 0 has no logarithm.
final Uint8List kGfLog = _buildLog(kGfExp);

/// The polynomial `x^8 + x^4 + x^3 + x^2 + 1`, which the QR standard gives.
const _primitivePolynomial = 0x11d;

Uint8List _buildExp() {
  final exp = Uint8List(512);
  var power = 1;
  for (var i = 0; i < exp.length; i++) {
    exp[i] = power;
    power <<= 1;
    if (power & 0x100 != 0) power ^= _primitivePolynomial;
  }
  return exp;
}

Uint8List _buildLog(Uint8List exp) {
  final log = Uint8List(256);
  for (var i = 0; i < 256; i++) {
    log[exp[i]] = i;
  }
  return log;
}
