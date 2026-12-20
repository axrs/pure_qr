import 'package:pure_qr/src/bitmap.dart';
import 'package:test/test.dart';

import 'test_utils.dart';

void main() {
  group('Bitmap', () {
    test('a new bitmap has no defined pixel', () {
      final b = Bitmap(width: 5, height: 10);

      expect((b.width, b.height), (5, 10));
      expect(b.definedWords, everyElement(0));
    });

    test('a new bitmap gets the pixels of its data', () {
      const data = [
        [true, false],
        [null, true],
      ];

      expect('${Bitmap(width: 2, height: 2, data: data)}', 'X \n?X');
    });

    test('fromString reads X as a dark pixel', () {
      const s = '''
X  
 X 
  X
''';
      final b = Bitmap.fromString(s);
      expect(b.width, equals(3));
      expect(b.height, equals(3));
      expect(b.get(x: 0, y: 0), isTrue);
      expect(b.get(x: 1, y: 1), isTrue);
      expect(b.get(x: 2, y: 2), isTrue);
      expect(b.get(x: 1, y: 0), isFalse);
    });

    test('isInside is true only for a position in the bitmap', () {
      final b = Bitmap(width: 10, height: 10);
      expect(b.isInside(x: 0, y: 0), isTrue);
      expect(b.isInside(x: 9, y: 9), isTrue);
      expect(b.isInside(x: -1, y: 0), isFalse);
      expect(b.isInside(x: 0, y: 10), isFalse);
    });

    test('rectV fills its area and nothing else', () {
      final b = blankBitmap(4)..rectV(c: (x: 1, y: 1), size: (width: 2, height: 2), v: true);

      expect('$b', '    \n XX \n XX \n    ');
    });

    test('rectV fills an area with more than 32 columns', () {
      final b = blankBitmap(100)..rectV(c: (x: 10, y: 0), size: (width: 80, height: 1), v: true);

      expect('$b'.split('\n').first, '${' ' * 10}${'X' * 80}${' ' * 10}');
    });

    test('embed copies another bitmap', () {
      final b1 = Bitmap.fromString('X \n X');
      final b2 = Bitmap(width: 5, height: 5)..embed(c: (x: 1, y: 1), src: b1);
      expect(b2.get(x: 1, y: 1), isTrue);
      expect(b2.get(x: 2, y: 1), isFalse);
      expect(b2.get(x: 2, y: 2), isTrue);
    });

    test('transpose changes the rows to columns', () {
      expect('${Bitmap.fromString('X  \n XX').transpose()}', 'X \n X\n X');
    });

    test('scale makes each pixel larger', () {
      expect('${Bitmap.fromString('X ').scale(factor: 2)}', 'XX  \nXX  ');
    });

    test('rectFn fills an area with the values of a function', () {
      final b = Bitmap(width: 5, height: 5)
        ..rectFn(c: (x: 0, y: 0), size: (width: 5, height: 5), fn: (p, curr) => (p.x + p.y).isEven);
      expect(b.get(x: 0, y: 0), isTrue);
      expect(b.get(x: 1, y: 0), isFalse);
      expect(b.get(x: 0, y: 1), isFalse);
      expect(b.get(x: 1, y: 1), isTrue);
    });

    final Map<String, Bitmap Function()> invalid = {
      'a width of 0': () => Bitmap(width: 0, height: 5),
      'a height of 0': () => Bitmap(width: 5, height: 0),
      'a scale of 0': () => Bitmap(width: 5, height: 5).scale(factor: 0),
      'lines with different lengths': () => Bitmap.fromString('X\nXX'),
      'an unknown symbol': () => Bitmap.fromString('A'),
      'data with a missing row': () => Bitmap(
        width: 1,
        height: 2,
        data: [
          [true],
        ],
      ),
      'data with a short row': () => Bitmap(
        width: 2,
        height: 2,
        data: [
          [true, true],
          [true],
        ],
      ),
    };
    for (final MapEntry(key: name, value: create) in invalid.entries) {
      test('$name is an ArgumentError', () {
        expect(create, throwsArgumentError);
      });
    }

    test('toString gives the text that fromString reads', () {
      final b = Bitmap.fromString('X?\n X');
      expect(b.toString(), equals('X?\n X'));
    });

    // One character shows two rows. A dark pixel has no ink, because a terminal has a dark background.
    const ascii = {'X \n X': '▄▀\n', ' \n ': '█\n', 'X\nX': ' \n'};
    for (final MapEntry(key: pixels, value: text) in ascii.entries) {
      test('toASCII of ${pixels.split('\n')} is "${text.trimRight()}"', () {
        expect(Bitmap.fromString(pixels).toASCII(), text);
      });
    }

    test('rectSlice gives a part of the bitmap', () {
      final b = Bitmap.fromString('XXX\nX X\nXXX');
      final s = b.rectSlice(offset: 1, size: 1);
      expect(s.width, equals(1));
      expect(s.height, equals(1));
      expect(s.get(x: 0, y: 0), isFalse);
    });

    test('hLineV draws a horizontal line', () {
      final b = blankBitmap(4)..hLineV(c: (x: 1, y: 1), len: 2, v: true);

      expect('$b', '    \n XX \n    \n    ');
    });

    test('vLineV draws a vertical line', () {
      final b = blankBitmap(4)..vLineV(c: (x: 2, y: 1), len: 3, v: true);

      expect('$b', '    \n  X \n  X \n  X ');
    });

    test('getRuns gives the length of each run of one color', () {
      final runs = <int>[];
      Bitmap.fromString('XXX XX').getRuns(0, runs.add);

      expect(runs, [3, 1, 2]);
    });

    test('countBoxes2x2 counts the blocks with one color', () {
      expect(Bitmap.fromString('XXX\nXXX').countBoxes2x2(0), 2);
    });

    test('countPatternInRow counts a pattern that overlaps', () {
      expect(Bitmap.fromString('X X X').countPatternInRow(0, 3, 5, 5), 2);
    });

    test('popcnt counts all the pixels of a full word', () {
      final b = Bitmap(width: 40, height: 2)..rectV(c: (x: 0, y: 0), size: (width: 40, height: 2), v: true);
      expect(b.popcnt(), equals(80));
    });

    test('popcnt ignores the pixels from before a reset to a smaller size', () {
      final b = Bitmap(width: 40, height: 40)
        ..rectV(c: (x: 0, y: 0), size: (width: 40, height: 40), v: true)
        ..reset(width: 8, height: 8);
      expect(b.popcnt(), equals(0));
    });

    test('popcnt counts the dark pixels', () {
      final b = Bitmap.fromString('X X X');
      expect(b.popcnt(), equals(3));
    });

    test('set with null does not define the pixel', () {
      final b = Bitmap(width: 1, height: 1)..set(x: 0, y: 0, v: null);
      expect(b.isDefined(x: 0, y: 0), isFalse);
    });

    test('a rectangle with a negative x starts from the right edge', () {
      final b = Bitmap(width: 5, height: 5)..rectV(c: (x: -1, y: 0), size: (width: 1, height: 1), v: true);

      expect(b.get(x: 4, y: 0), isTrue);
    });
  });
}
