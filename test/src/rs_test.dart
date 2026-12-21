import 'dart:typed_data';

import 'package:pure_qr/src/gf.dart';
import 'package:pure_qr/src/rs.dart';
import 'package:test/test.dart';

final Uint8List _data = .fromList([for (var i = 0; i < 100; i++) i * 73 % 256]);

void main() {
  for (final eccWords in [1, 7, 10, 30, 32, 33, 68]) {
    test('encode returns the remainder for $eccWords words', () {
      final divisor = Gf.divisorPoly(degree: eccWords);

      expect(Rs(eccWords: eccWords).encode(_data), Gf.remainderPoly([..._data, ...Uint8List(eccWords)], divisor));
    });

    test('decode corrects ${eccWords ~/ 2} errors with $eccWords words', () {
      final rs = Rs(eccWords: eccWords);
      final block = Uint8List.fromList([..._data, ...rs.encode(_data)]);
      final damaged = Uint8List.fromList(block);
      for (var i = 0; i < eccWords ~/ 2; i++) {
        damaged[3 * i] ^= 0x55;
      }

      expect(rs.decode(damaged), block);
    });
  }

  test('decode corrects an error in the error correction words', () {
    const rs = Rs(eccWords: 10);
    final block = Uint8List.fromList([..._data, ...rs.encode(_data)]);

    expect(rs.decode(Uint8List.fromList(block)..last ^= 1), block);
  });
}
