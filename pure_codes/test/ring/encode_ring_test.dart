import 'package:pure_codes/pure_codes.dart';
import 'package:pure_codes/src/ring/ring_headers.dart';
import 'package:pure_codes/src/ring/ring_layout.dart';
import 'package:test/test.dart';

import 'ring_test_utils.dart';

Matcher _failsWith(CodeFailureReason reason) => isA<CodeFailure<Object>>().having((f) => f.reason, 'reason', reason);

void main() {
  test('the modules of a code do not change between versions of the package', () {
    // If this test fails, the format is different, and a reader cannot read the codes from before the change.
    final bitmap = ringOf('hello').toBitmap(border: 0);
    final rows = [
      for (var y = 0; y < bitmap.height; y++)
        [for (var x = 0; x < bitmap.width; x++) bitmap.get(x: x, y: y) ? '#' : '.'].join(),
    ];

    expect(rows, _hello);
  });

  test('a code has a dark ring and then a light ring', () {
    final code = ringOf('rings');
    final last = code.size - 1;

    expect([for (var i = 0; i <= last; i++) code.isDark(x: i, y: 0)], everyElement(isTrue));
    expect([for (var i = 1; i < last; i++) code.isDark(x: last - 1, y: i)], everyElement(isFalse));
  });

  test('a code is smaller than a QR code with the same text and its quiet zone', () {
    // The QR code has version 6: 41 modules and a quiet zone of 4 modules on each side.
    expect(ringOf(sampleText).size + 2, lessThan(41 + 8));
  });

  test('free space becomes error correction', () {
    final smallest = ringOf('hi', opts: const RingOpts(ecc: .low));

    expect(smallest.size, 22);
    expect(smallest.parityPercent, greaterThan(60));
  });

  for (final (ecc, percent) in const [
    (ErrorCorrection.low, 22),
    (ErrorCorrection.medium, 38),
    (ErrorCorrection.quartile, 54),
    (ErrorCorrection.high, 66),
  ]) {
    test('the error correction ${ecc.name} is $percent% or more', () {
      expect(ringOf(sampleText, opts: RingOpts(ecc: ecc)).parityPercent, greaterThanOrEqualTo(percent));
    });
  }

  test('a code can have a selected size', () {
    expect(ringOf('size', opts: const RingOpts(size: 40)).size, 40);
  });

  for (final size in [20, 23, 184]) {
    test('the size $size is not valid', () {
      expect(
        encodeRing(
          text: 'a',
          opts: RingOpts(size: size),
        ),
        _failsWith(.invalidOptions),
      );
    });
  }

  test('a text that is too long for the size is a failure', () {
    expect(encodeRing(text: sampleText * 2, opts: const RingOpts(size: 22)), _failsWith(.textTooLong));
  });

  test('a text that is too long for each size is a failure', () {
    expect(encodeRing(text: 'x' * 20000), _failsWith(.textTooLong));
  });

  test('toSvg draws each dark module', () {
    final code = ringOf('svg');
    final modules = [for (var i = 0; i < code.size * code.size; i++) code.isDark(x: i % code.size, y: i ~/ code.size)];

    expect('h1v1h-1z'.allMatches(code.toSvg()), hasLength(modules.where((isDark) => isDark).length));
  });

  test('the headers of a size are different from each other in each orientation', () {
    int distance(List<int> a, List<int> b, int orientation) => [
      for (var i = 0; i < kHeaderLength; i++) a[i] == b[headerIndexOf(orientation, i)] ? 0 : 1,
    ].reduce((sum, value) => sum + value);
    final headers = ringHeadersOf(64);

    final distances = [
      for (final a in headers)
        for (final b in headers)
          for (var orientation = 0; orientation < kOrientations; orientation++)
            if (!identical(a, b) || orientation > 0) distance(a, b, orientation),
    ];

    expect(distances, everyElement(greaterThanOrEqualTo(kHeaderDistance)));
  });

  test('each module inside the rings has one purpose', () {
    final layout = RingLayout.of(48);
    final modules = [...headerModulesOf(48), ...layout.data];

    expect(modules.toSet(), hasLength(modules.length));
    expect(modules, hasLength(44 * 44));
  });
}

const _hello = <String>[
  '######################',
  '#....................#',
  '#..#..#.##...#.##.##.#',
  '#.##.##..#.###..####.#',
  '#.#..#....#.#......#.#',
  '#..#.#..#..#####.#...#',
  '#..##.###.##.#..#....#',
  '#..##.##..#......#.#.#',
  '#......#.###.###...#.#',
  '#.#..##..#.#####..#..#',
  '#..#.##.#####...#.##.#',
  '#.##.####..##.#.#..#.#',
  '#.#.##..##.##.#.####.#',
  '#.#.#..#..#####....#.#',
  '#..#.....###.#.#.##..#',
  '#.####.#.####..####..#',
  '#...#...#.####.##..#.#',
  '#.#.#############.#..#',
  '#..#..#...#...#.#..#.#',
  '#.###....##.#..###...#',
  '#....................#',
  '######################',
];
