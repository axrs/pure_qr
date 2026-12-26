import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_codes/src/core/median.dart';
import 'package:test/test.dart';

void main() {
  test('valueAtRank returns the same value as a sort', () {
    final random = math.Random(1);
    for (var length = 1; length < 60; length++) {
      // Some values are equal.
      final values = [for (var i = 0; i < length; i++) random.nextInt(20) / 4];
      final sorted = [...values]..sort();
      for (var rank = 0; rank < length; rank++) {
        expect(valueAtRank(Float64List.fromList(values), rank), sorted[rank]);
      }
      expect(medianOf(Float64List.fromList(values)), sorted[length ~/ 2]);
    }
  });
}
