import 'package:pure_codes/pure_codes.dart';
import 'package:test/test.dart';

/// The code of `Pure codes, 2026` from a different encoder, the package `barcode`.
const _reference = [
  '#..##.#..##....####',
  '...#....#.##.#####.',
  '##...##..#####.#.##',
  '####..#...#.##..#..',
  '....##.#..###.#.##.',
  '#...###############',
  '##.#.#.......#.##..',
  '.##..#.#####.####.#',
  '..####.#...#.#..###',
  '###..#.#.#.#.#...##',
  '.....#.#...#.###.#.',
  '##.#.#.#####.###...',
  '..#.##.......#.#.#.',
  '..##.############.#',
  '.###..###..........',
  '#..####.#.#.....##.',
  '.#.####...#..##....',
  '....##.###.###....#',
  '.#.....#...##.#...#',
];

AztecSymbol _symbolOf(String text, {int minParityPercent = 23}) =>
    encodeAztec(text: text, minParityPercent: minParityPercent).valueOrNull!;

void main() {
  test('encodeAztec gives the same modules as a different encoder', () {
    final code = _symbolOf('Pure codes, 2026');

    expect(code.size, _reference.length);
    for (final (y, row) in _reference.indexed) {
      expect(
        [for (var x = 0; x < code.size; x++) code.isDark(x: x, y: y) ? '#' : '.'].join(),
        row,
        reason: 'row $y',
      );
    }
  });

  test('encodeAztec uses the smallest size', () {
    expect(_symbolOf('A').size, 15);
    expect(_symbolOf('A').isCompact, isTrue);
    expect(_symbolOf('1' * 3000).size, lessThanOrEqualTo(151));
    expect(_symbolOf('a' * 60).size, lessThan(_symbolOf('a' * 60, minParityPercent: 80).size));
  });

  test('encodeAztec gives the error correction of the caller, or more', () {
    for (final percent in [5, 23, 50, 90]) {
      expect(_symbolOf('Some text', minParityPercent: percent).parityPercent, greaterThanOrEqualTo(percent));
    }
  });

  test('encodeAztec draws the reference grid of a full code to its edge', () {
    final code = _symbolOf('A' * 583, minParityPercent: 10);

    expect((code.size, code.isCompact), (67, false));
    // The lines have a distance of 16 modules from each other. This is the outer line, next to the edge.
    expect([for (var y = 3; y < 9; y++) code.isDark(x: 1, y: y)], [true, false, true, false, true, false]);
  });

  test('encodeAztec returns a failure for a text or an option that it cannot use', () {
    CodeFailureReason? reasonOf(CodeResult<AztecSymbol> result) =>
        result is CodeFailure<AztecSymbol> ? result.reason : null;

    expect(reasonOf(encodeAztec(text: '')), CodeFailureReason.unsupportedText);
    expect(reasonOf(encodeAztec(text: 'a' * 3500)), CodeFailureReason.textTooLong);
    expect(reasonOf(encodeAztec(text: 'a' * 5000)), CodeFailureReason.textTooLong);
    expect(reasonOf(encodeAztec(text: 'a', minParityPercent: 4)), CodeFailureReason.invalidOptions);
    expect(reasonOf(encodeAztec(text: 'a', minParityPercent: 91)), CodeFailureReason.invalidOptions);
  });

  test('a symbol gives a bitmap, an image and SVG text', () {
    final code = _symbolOf('A');

    expect(code.toBitmap().width, code.size + 2);
    expect(code.toBitmap(border: 0, scale: 3).width, 3 * code.size);
    expect(code.toImage(border: 0, scale: 2).width, 2 * code.size);
    expect(code.toSvg(), startsWith('<svg'));
    expect(code.isDark(x: -1, y: 0), isFalse);
  });
}
