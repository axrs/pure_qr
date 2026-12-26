import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_qr/src/block_grid.dart';
import 'package:pure_qr/src/block_measurer.dart';
import 'package:test/test.dart';

void main() {
  final random = math.Random(1);
  final pictures = <String, int Function(int index)>{
    'noise': (_) => random.nextInt(256),
    'only 0 and 255': (_) => random.nextBool() ? 0 : 255,
    'only 255': (_) => 255,
    'equal rows': (index) => index % 24 * 10,
  };
  for (final MapEntry(key: name, value: brightnessAt) in pictures.entries) {
    test('the blocks of $name have the correct average, minimum and maximum', () {
      const grid = BlockGrid(width: 24, height: 16);
      final brightness = Uint8List.fromList([for (var i = 0; i < 24 * 16; i++) brightnessAt(i)]);
      final blocks = Uint32List(grid.length);
      measureBlocks(grid, brightness, packPixels(grid, brightness), out: blocks);

      for (var index = 0; index < grid.length; index++) {
        final (left, top) = (index % 3 * 8, index ~/ 3 * 8);
        final pixels = [for (var i = 0; i < 64; i++) brightness[(top + i ~/ 8) * 24 + left + i % 8]];
        final block = Block(blocks[index]);
        expect(
          (block.average, block.min, block.max),
          (pixels.reduce((a, b) => a + b) >> 6, pixels.reduce(math.min), pixels.reduce(math.max)),
        );
      }
    });
  }
}
