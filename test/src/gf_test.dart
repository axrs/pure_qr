import 'package:test/test.dart';
import 'package:dart_pmqr/src/gf.dart';

void main() {
  group('Gf', () {
    test('exp(x) should return alpha^x', () {
      expect(Gf.exp(x: 0), equals(1));
      expect(Gf.exp(x: 1), equals(2));
      expect(Gf.exp(x: 2), equals(4));
      expect(Gf.exp(x: 7), equals(128));
      expect(Gf.exp(x: 8), equals(128 << 1 ^ 0x11d)); // 256 ^ 285 = 29
      expect(Gf.exp(x: 255), equals(1));
    });

    test('log(x) should return the exponent of alpha', () {
      expect(Gf.log(x: 1), equals(0));
      expect(Gf.log(x: 2), equals(1));
      expect(Gf.log(x: 4), equals(2));
      expect(Gf.log(x: 128), equals(7));
      expect(Gf.log(x: 29), equals(8));
    });

    test('log(0) should throw ArgumentError', () {
      expect(() => Gf.log(x: 0), throwsArgumentError);
    });

    test('mul(x, y) should multiply elements in GF(2^8)', () {
      expect(Gf.mul(x: 0, y: 5), equals(0));
      expect(Gf.mul(x: 5, y: 0), equals(0));
      expect(Gf.mul(x: 1, y: 5), equals(5));
      expect(Gf.mul(x: 5, y: 1), equals(5));
      // 2 * 2 = 4 (alpha^1 * alpha^1 = alpha^2)
      expect(Gf.mul(x: 2, y: 2), equals(4));
      // 128 * 2 = alpha^7 * alpha^1 = alpha^8 = 29
      expect(Gf.mul(x: 128, y: 2), equals(29));
    });

    test('add(x, y) should XOR elements', () {
      expect(Gf.add(x: 5, y: 3), equals(5 ^ 3));
      expect(Gf.add(x: 128, y: 128), equals(0));
    });

    test('pow(x, e) should return x^e', () {
      expect(Gf.pow(x: 0, e: 5), equals(0));
      expect(Gf.pow(x: 2, e: 0), equals(1));
      expect(Gf.pow(x: 2, e: 1), equals(2));
      expect(Gf.pow(x: 2, e: 2), equals(4));
      expect(Gf.pow(x: 2, e: 8), equals(29));
      expect(Gf.pow(x: 128, e: 2), equals(Gf.mul(x: 128, y: 128)));
    });

    test('inv(x) should return multiplicative inverse', () {
      expect(() => Gf.inv(x: 0), throwsArgumentError);
      for (var i = 1; i < 256; i++) {
        final inv = Gf.inv(x: i);
        expect(
          Gf.mul(x: i, y: inv),
          equals(1),
          reason: 'Inverse of $i is $inv',
        );
      }
    });
  });
}
