import 'dart:typed_data';

import 'package:pure_qr/src/gf.dart';
import 'package:pure_qr/src/rs.dart';
import 'package:test/test.dart';

void main() {
  group('Gf Polynomial', () {
    test('polynomial normalization', () {
      expect(Gf.polynomial([0, 0, 1, 2]), [1, 2]);
      expect(Gf.polynomial([0, 0, 0]), [0]);
    });

    test('mulPoly', () {
      // (x + 1) * (x + 1) = x^2 + (1^1)x + 1 = x^2 + 0x + 1 in GF(2)
      // but we are in GF(2^8)
      // (x + 2) * (x + 3) = x^2 + (2^3)x + (2*3) = x^2 + 1x + 6
      expect(Gf.mulPoly([1, 2], [1, 3]), [1, 1, 6]);
    });

    test('addPoly', () {
      expect(Gf.addPoly([1, 2], [1, 3]), [1]); // [1^1, 2^3] = [0, 1] -> [1]
      expect(Gf.addPoly([1, 2], [1]), [1, 3]); // [1, 2^1] = [1, 3]
    });
  });

  group('Rs', () {
    test('encode/decode cycle', () {
      const rs = Rs(eccWords: 2);
      final data = Uint8List.fromList([1, 2, 3]);
      final encoded = rs.encode(data);
      expect(encoded.length, 2);

      final received = Uint8List.fromList([...data, ...encoded]);
      final decoded = rs.decode(received);
      expect(decoded.sublist(0, 3), data);

      // Introduce an error
      received[0] ^= 0xFF;
      final corrected = rs.decode(received);
      expect(corrected.sublist(0, 3), data);
    });

    test('decode with more errors than capacity throws', () {
      const rs = Rs(eccWords: 2); // can correct 1 error
      final data = Uint8List.fromList([1, 2, 3]);
      final encoded = rs.encode(data);
      final received = Uint8List.fromList([...data, ...encoded]);
      received[0] ^= 0xFF;
      received[1] ^= 0xFF; // 2 errors
      expect(() => rs.decode(received), throwsException);
    });
  });
}
