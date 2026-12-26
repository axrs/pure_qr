import 'dart:math' as math;

import 'package:pure_codes/pure_codes.dart';
import 'package:pure_codes/src/barcode/scan_line.dart';
import 'package:pure_codes/src/core/region.dart';
import 'package:pure_codes/src/shared_image.dart';
import 'package:test/test.dart';

import 'ring/ring_test_utils.dart' show sheetOf;

final CodeImage _sheet = sheetOf([
  encodeBarcode(text: 'parcel 7', format: .code128).valueOrNull!.toImage(scale: 2, height: 40),
  encodeRing(text: 'ring text').valueOrNull!.toImage(scale: 8),
  encodeAztec(text: 'aztec text').valueOrNull!.toImage(scale: 8),
]);

void main() {
  test('a color image and its gray form give the same level', () {
    final CodeImage(:width, :height, :data) = _sheet;
    final gray = SharedImage(_sheet).original.image;
    final color = CodeImage(
      width: width,
      height: height,
      data: .fromList([
        for (var i = 0; i < width * height; i++) ...[gray.data[i], gray.data[i], gray.data[i], 255],
      ]),
      format: .rgba,
    );

    expect(data, isNotEmpty);
    expect(SharedImage(color).original.image.data, gray.data);
  });

  test('the levels are the full image and then smaller copies, and each form is made one time', () {
    final shared = SharedImage(_sheet);
    final levels = shared.levels.toList();

    expect(levels.length, greaterThan(1));
    expect(levels.first, same(shared.original));
    for (final (i, level) in levels.indexed) {
      expect(level.scale, 1 << i);
      expect(level.image.width, closeTo(_sheet.width / level.scale, 1));
      expect(level.bitmap, same(shared.levels.elementAt(i).bitmap));
      expect(level.regions, same(shared.levels.elementAt(i).regions));
    }
  });

  test('a region map gives the same regions for each smallest side', () {
    final bitmap = SharedImage(_sheet).original.bitmap;
    final map = RegionMap(bitmap);
    for (final side in [10, 20, 60]) {
      final regions = map.largest(minSide: side, limit: 50);
      final expected = findRegions(bitmap, minSide: side, limit: 50);
      expect(regions, isNotEmpty);
      expect(
        [for (final r in regions) (r.top, r.bottom, r.isDark)],
        [for (final r in expected) (r.top, r.bottom, r.isDark)],
      );
    }
  });

  test('CodeDecoder gives the same codes together as one kind after the other', () {
    List<String> read(Set<CodeFormat> formats) => [
      for (final code in CodeDecoder.decode(_sheet, formats: formats).valueOrNull ?? const <ScannedCode>[])
        '${code.format} ${code.text} ${code.corners}',
    ];

    final together = read(CodeFormat.all);
    expect(together, hasLength(3));
    expect(
      together,
      unorderedEquals([
        for (final format in CodeFormat.all) ...read({format}),
      ]),
    );
  });

  test('a line through a point has the length of the caller, but does not go out of the image', () {
    const size = (100, 50);
    final inside = lineThrough((x: 50, y: 25), angle: 45, reach: 10, size: size)!;
    expect(inside.length, closeTo(20, 1));
    expect(inside.start.x, closeTo(50 - 10 * math.sqrt1_2, 1));
    expect(lineThrough((x: 5, y: 25), angle: 0, reach: 10, size: size)!.length, closeTo(15, 1));
  });
}
