import 'dart:typed_data';

import 'package:pure_codes/src/core/gf.dart';
import 'package:pure_codes/src/core/rs.dart';
import 'package:test/test.dart';

final Uint8List _data = .fromList([for (var i = 0; i < 100; i++) i * 73 % 256]);

void main() {
  for (final eccWords in [1, 7, 10, 30, 32, 33, 68]) {
    test('encode returns the remainder for $eccWords words', () {
      final divisor = Gf.divisorPoly(degree: eccWords);

      expect(Rs(eccWords: eccWords).encode(_data), Gf.remainderPoly([..._data, ...Uint8List(eccWords)], divisor));
    });
  }
}
