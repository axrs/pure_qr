import 'dart:math' as math;

import 'package:pure_codes/src/core/word_field.dart';
import 'package:test/test.dart';

void main() {
  for (final (bits, polynomial) in [(4, 0x13), (6, 0x43), (8, 0x12D), (10, 0x409), (12, 0x1069)]) {
    test('repair corrects the damage of words with $bits bits', () {
      final field = WordField(bits, polynomial: polynomial);
      final random = math.Random(bits);
      final data = List.generate(7, (_) => random.nextInt(field.order + 1));
      final words = field.addParity(data, 8);

      expect(words.take(7), data);
      expect(field.repair(words, 8), words);
      for (var errors = 1; errors <= 4; errors++) {
        final damaged = [...words];
        final positions = ([for (var i = 0; i < words.length; i++) i]..shuffle(random)).take(errors);
        for (final position in positions) {
          damaged[position] ^= 1 + random.nextInt(field.order);
        }
        expect(field.repair(damaged, 8), words, reason: '$errors errors');
      }
    });
  }

  test('repair returns null if there is too much damage', () {
    final field = WordField(10, polynomial: 0x409);
    final words = field.addParity([for (var i = 0; i < 60; i++) i], 10);

    expect(field.repair([for (final (i, word) in words.indexed) i < 9 ? word ^ 5 + i : word], 10), isNull);
  });
}
