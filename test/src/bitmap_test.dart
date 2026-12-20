import 'package:pure_qr/src/bitmap.dart';
import 'package:test/test.dart';

void main() {
  group('Bitmap', () {
    test('Constructor should initialize dimensions and data', () {
      final b = Bitmap(width: 5, height: 10);
      expect(b.width, equals(5));
      expect(b.height, equals(10));
      for (var y = 0; y < 10; y++) {
        for (var x = 0; x < 5; x++) {
          expect(b.isDefined(x: x, y: y), isFalse);
        }
      }
    });

    test('Constructor with data should initialize values', () {
      final data = [
        [true, false],
        [null, true],
      ];
      final b = Bitmap(width: 2, height: 2, data: data);
      expect(b.isDefined(x: 0, y: 0), isTrue);
      expect(b.get(x: 0, y: 0), isTrue);
      expect(b.isDefined(x: 1, y: 0), isTrue);
      expect(b.get(x: 1, y: 0), isFalse);
      expect(b.isDefined(x: 0, y: 1), isFalse);
      expect(b.isDefined(x: 1, y: 1), isTrue);
      expect(b.get(x: 1, y: 1), isTrue);
    });

    test('fromString should create bitmap from ASCII', () {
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

    test('isInside should work correctly', () {
      final b = Bitmap(width: 10, height: 10);
      expect(b.isInside(x: 0, y: 0), isTrue);
      expect(b.isInside(x: 9, y: 9), isTrue);
      expect(b.isInside(x: -1, y: 0), isFalse);
      expect(b.isInside(x: 0, y: 10), isFalse);
    });

    test('rect with boolean value should fill area', () {
      final b = Bitmap(width: 10, height: 10)..rectV(c: (x: 2, y: 2), size: (width: 3, height: 3), v: true);
      for (var y = 2; y < 5; y++) {
        for (var x = 2; x < 5; x++) {
          expect(b.get(x: x, y: y), isTrue);
        }
      }
      expect(b.isDefined(x: 1, y: 2), isFalse);
    });

    test('rect with wide area should work', () {
      final b = Bitmap(width: 100, height: 10)..rectV(c: (x: 10, y: 0), size: (width: 80, height: 5), v: true);
      for (var x = 10; x < 90; x++) {
        expect(b.get(x: x, y: 2), isTrue);
      }
    });

    test('embed should copy another bitmap', () {
      final b1 = Bitmap.fromString('X \n X');
      final b2 = Bitmap(width: 5, height: 5)..embed(c: (x: 1, y: 1), src: b1);
      expect(b2.get(x: 1, y: 1), isTrue);
      expect(b2.get(x: 2, y: 1), isFalse);
      expect(b2.get(x: 2, y: 2), isTrue);
    });

    test('transpose should swap coordinates', () {
      final b = Bitmap.fromString('X  \n XX');
      // b:
      // x=0 y=0 : X
      // x=1 y=0 :
      // x=2 y=0 :
      // x=0 y=1 : X
      // x=1 y=1 : X
      // x=2 y=1 :
      final t = b.transpose();
      expect(t.width, equals(2));
      expect(t.height, equals(3));

      expect(t.get(x: 0, y: 0), equals(b.get(x: 0, y: 0)));
      expect(t.get(x: 1, y: 0), equals(b.get(x: 0, y: 1)));
      expect(t.get(x: 0, y: 1), equals(b.get(x: 1, y: 0)));
      expect(t.get(x: 1, y: 1), equals(b.get(x: 1, y: 1)));
      expect(t.get(x: 0, y: 2), equals(b.get(x: 2, y: 0)));
      expect(t.get(x: 1, y: 2), equals(b.get(x: 2, y: 1)));
    });

    test('scale should multiply pixel size', () {
      final b = Bitmap.fromString('X ');
      final s = b.scale(factor: 2);
      expect(s.width, equals(4));
      expect(s.height, equals(2));
      expect(s.get(x: 0, y: 0), isTrue);
      expect(s.get(x: 1, y: 0), isTrue);
      expect(s.get(x: 2, y: 0), isFalse);
      expect(s.get(x: 3, y: 0), isFalse);
    });

    test('rect with function should work', () {
      final b = Bitmap(width: 5, height: 5)
        ..rectFn(c: (x: 0, y: 0), size: (width: 5, height: 5), fn: (p, curr) => (p.x + p.y).isEven);
      expect(b.get(x: 0, y: 0), isTrue);
      expect(b.get(x: 1, y: 0), isFalse);
      expect(b.get(x: 0, y: 1), isFalse);
      expect(b.get(x: 1, y: 1), isTrue);
    });

    test('rect with invalid arguments should be handled', () {
      final b = Bitmap(width: 5, height: 5);
      expect(() => Bitmap(width: 0, height: 5), throwsArgumentError);
      expect(() => Bitmap(width: 5, height: 0), throwsArgumentError);
      expect(() => b.scale(factor: 0), throwsArgumentError);
      expect(() => Bitmap.fromString('X\nXX'), throwsArgumentError);
      expect(
        () => Bitmap(
          width: 2,
          height: 2,
          data: [
            [true],
          ],
        ),
        throwsArgumentError,
      );
      expect(
        () => Bitmap(
          width: 2,
          height: 2,
          data: [
            [true, true],
            [true],
          ],
        ),
        throwsArgumentError,
      );
    });
    test('toString should return ASCII representation', () {
      final b = Bitmap.fromString('X?\n X');
      expect(b.toString(), equals('X?\n X'));
    });

    test('toASCII should return block character representation', () {
      final b = Bitmap(width: 2, height: 2)
        ..set(x: 0, y: 0, v: true) // dark
        ..set(x: 1, y: 0, v: false) // light
        ..set(x: 0, y: 1, v: false) // light
        ..set(x: 1, y: 1, v: true); // dark

      // y=0: [dark, light] -> [true, false] -> '▄', '▀' ?
      // No, toASCII logic:
      // x=0: first=T, second=F -> '▄'
      // x=1: first=F, second=T -> '▀'
      // Result: '▄▀\n'
      expect(b.toASCII(), equals('▄▀\n'));

      final b2 = Bitmap(width: 1, height: 2)
        ..set(x: 0, y: 0, v: false)
        ..set(x: 0, y: 1, v: false);
      expect(b2.toASCII(), equals('█\n'));

      final b3 = Bitmap(width: 1, height: 2)
        ..set(x: 0, y: 0, v: true)
        ..set(x: 0, y: 1, v: true);
      expect(b3.toASCII(), equals(' \n'));
    });

    test('rectSlice should return a sub-bitmap', () {
      final b = Bitmap.fromString('XXX\nX X\nXXX');
      final s = b.rectSlice(offset: 1, size: 1);
      expect(s.width, equals(1));
      expect(s.height, equals(1));
      expect(s.get(x: 0, y: 0), isFalse);
    });

    test('hLine and vLine should draw lines', () {
      final b = Bitmap(width: 5, height: 5)..hLineV(c: (x: 1, y: 1), len: 3, v: true);
      expect(b.get(x: 1, y: 1), isTrue);
      expect(b.get(x: 2, y: 1), isTrue);
      expect(b.get(x: 3, y: 1), isTrue);
      expect(b.get(x: 4, y: 1), isFalse);

      b.vLineV(c: (x: 2, y: 2), len: 3, v: true);
      expect(b.get(x: 2, y: 2), isTrue);
      expect(b.get(x: 2, y: 3), isTrue);
      expect(b.get(x: 2, y: 4), isTrue);
    });

    test('getRuns and countBoxes should work', () {
      final b = Bitmap.fromString('XXXXX');
      final runs = <int>[];
      b.getRuns(0, runs.add);
      expect(runs, equals([5]));

      final b2 = Bitmap.fromString('XX\nXX');
      expect(b2.countBoxes2x2(0), equals(1));

      final b3 = Bitmap.fromString('X X X');
      // X X X is T F T F T.
      // 3-bit sliding window:
      // x=2: bits = (bits << 1 | 1) & 7 = (010 | 1) = 5 (101)
      // x=3: bits = (bits << 1 | 0) & 7 = (101 << 1 | 0) & 7 = 010 & 7 = 2 (010)
      // x=4: bits = (bits << 1 | 1) & 7 = (010 << 1 | 1) & 7 = 101 & 7 = 5 (101)
      // Pattern 5 (101) matches at x=2 and x=4.
      expect(b3.countPatternInRow(0, 3, 5, 5), equals(2));
    });

    test('Bitmap fromString should throw on unknown symbol', () {
      expect(() => Bitmap.fromString('A'), throwsArgumentError);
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

    test('Bitmap popcnt should work', () {
      final b = Bitmap.fromString('X X X');
      expect(b.popcnt(), equals(3));
    });

    test('Bitmap set with null should do nothing', () {
      final b = Bitmap(width: 1, height: 1)..set(x: 0, y: 0, v: null);
      expect(b.isDefined(x: 0, y: 0), isFalse);
    });

    test('Bitmap _mod utility should work', () {
      // Since _mod is top-level in lib/src/bitmap.dart, it's not exported.
      // But rect() uses it.
      final b = Bitmap(width: 5, height: 5)
        // rect() handles negative c.x by using _mod
        ..rectV(c: (x: -1, y: 0), size: (width: 1, height: 1), v: true);
      expect(b.get(x: 4, y: 0), isTrue);
    });
  });
}
