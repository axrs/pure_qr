import 'package:pure_codes/pure_codes.dart';
import 'package:test/test.dart';

Bitmap _light(int width, int height) =>
    Bitmap(width: width, height: height)..rectV(c: (x: 0, y: 0), size: (width: width, height: height), v: false);

void main() {
  test('a new bitmap has no defined pixel', () {
    expect('${Bitmap(width: 2, height: 2)}', '??\n??');
  });

  test('a side that is less than 1 gives a bitmap with no pixels', () {
    expect(Bitmap(width: -1, height: 3).width, 0);
    expect(Bitmap(width: 2, height: -4).height, 0);
  });

  test('isInside is true only for a position in the bitmap', () {
    final bitmap = Bitmap(width: 3, height: 2);

    expect(bitmap.isInside(x: 2, y: 1), isTrue);
    expect([
      bitmap.isInside(x: 3, y: 1),
      bitmap.isInside(x: 2, y: 2),
      bitmap.isInside(x: -1, y: 0),
    ], everyElement(isFalse));
  });

  test('rectV fills an area with more than two words, and nothing else', () {
    final bitmap = _light(100, 3)..rectV(c: (x: 5, y: 1), size: (width: 90, height: 1), v: true);

    expect('$bitmap', '${' ' * 100}\n${' ' * 5}${'X' * 90}${' ' * 5}\n${' ' * 100}');
  });

  test('a rectangle with a negative x starts from the right edge', () {
    expect('${_light(4, 1)..rectV(c: (x: -1, y: 0), size: (width: 3, height: 1), v: true)}', '   X');
  });

  test('rectFn gives each pixel the value of the function', () {
    final bitmap = _light(3, 2)..rectFn(c: (x: 1, y: 0), size: (width: 2, height: 2), fn: (p, _) => p.x == p.y);

    expect('$bitmap', ' X \n  X');
  });

  test('set with null does not define the pixel', () {
    expect((Bitmap(width: 1, height: 1)..set(x: 0, y: 0, v: null)).isDefined(x: 0, y: 0), isFalse);
  });

  test('scale makes each pixel larger, and a factor of 0 gives a copy', () {
    final bitmap = _light(2, 1)..set(x: 1, y: 0, v: true);

    expect('${bitmap.scale(factor: 2)}', '  XX\n  XX');
    expect('${bitmap.scale(factor: 0)}', ' X');
  });

  test('border puts pixels around a bitmap that is wider than a word', () {
    final bitmap = _light(40, 1)..rectV(c: (x: 0, y: 0), size: (width: 40, height: 1), v: true);

    expect('${bitmap.border(size: 1, v: false)}', '${' ' * 42}\n ${'X' * 40} \n${' ' * 42}');
  });
}
