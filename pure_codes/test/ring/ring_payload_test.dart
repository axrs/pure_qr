import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_codes/src/core/rs.dart';
import 'package:pure_codes/src/ring/erasure_rs.dart';
import 'package:pure_codes/src/ring/ring_payload.dart';
import 'package:pure_codes/src/ring/text_coder.dart';
import 'package:test/test.dart';

void main() {
  group('packText', () {
    // The size of the content for the same text in a QR code, and here.
    for (final (text, qrBytes, ringBytes) in [
      ('0123456789' * 3, 13, 13),
      ('HELLO WORLD 123', 11, 11),
      ('https://www.kunsthalle-bremen.de/en/view', 40, 22),
      ('Bring the tickets to the main entrance at seven', 47, 25),
    ]) {
      test('needs $ringBytes bytes or less for "$text", and a QR code $qrBytes', () {
        final words = packText(text, limit: 1000);

        expect(words?.length, lessThanOrEqualTo(ringBytes + kPayloadHeadWords));
        expect(words == null ? null : unpackText(words), text);
      });
    }

    test('returns null if the text needs more words than the limit', () {
      expect(packText('a long text for four words', limit: 6), isNull);
    });
  });

  group('unpackText', () {
    test('returns null for a wrong checksum', () {
      final words = packText('checksum', limit: 100);

      expect(unpackText(words!..[2] ^= 1), isNull);
    });

    test('returns null for a length that is more than the content', () {
      expect(unpackText(.fromList([0x3F, 0xFF, 0, 0, 1])), isNull);
      expect(unpackText(.fromList([0x7F, 0xFF, 0, 0, 1])), isNull);
      expect(unpackText(.fromList([1])), isNull);
    });
  });

  group('compressText', () {
    test('gives the same bytes in each version of the package', () {
      // If this test fails, a reader cannot read the codes from before the change.
      expect(compressText(utf8.encode('https://dart.dev/guides'), limit: 100), [
        74,
        188,
        124,
        221,
        104,
        26,
        28,
        59,
        4,
        231,
        144,
      ]);
    });

    test('keeps each possible byte', () {
      final random = math.Random(7);
      final bytes = Uint8List.fromList([for (var i = 0; i < 3000; i++) random.nextInt(256)]);

      final compressed = compressText(bytes, limit: 5000);

      expect(expandText(compressed!, length: bytes.length), bytes);
    });
  });

  group('repairBlock', () {
    final random = math.Random(3);
    final data = Uint8List.fromList([for (var i = 0; i < 60; i++) random.nextInt(256)]);
    final block = Uint8List.fromList([...data, ...const Rs(eccWords: 20).encode(data)]);
    Uint8List damage(int count) => .fromList([for (final (i, word) in block.indexed) i < count ? word ^ 0x5A : word]);

    test('repairs half as many unknown errors as parity words', () {
      expect(repairBlock(damage(10), parity: 20), block);
      expect(repairBlock(damage(11), parity: 20), isNull);
    });

    test('repairs as many erasures as parity words', () {
      expect(repairBlock(damage(20), parity: 20, erasures: [for (var i = 0; i < 20; i++) i]), block);
    });

    test('repairs errors and erasures together', () {
      // 12 erasures need 12 parity words, and 4 errors need the other 8.
      expect(repairBlock(damage(16), parity: 20, erasures: [for (var i = 0; i < 12; i++) i]), block);
    });

    test('accepts an erasure at a correct word', () {
      expect(repairBlock(damage(2), parity: 20, erasures: [0, 1, 40, 79]), block);
    });

    test('returns null for more erasures than parity words', () {
      expect(repairBlock(block, parity: 20, erasures: [for (var i = 0; i < 21; i++) i]), isNull);
    });
  });
}
