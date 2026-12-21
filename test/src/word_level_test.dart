import 'dart:math';
import 'dart:typed_data';

import 'package:pure_qr/pure_qr.dart';
import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/encoder.dart';
import 'package:pure_qr/src/gf.dart';
import 'package:pure_qr/src/painter.dart';
import 'package:pure_qr/src/rs.dart';
import 'package:pure_qr/src/segment.dart';
import 'package:test/test.dart';

import 'test_utils.dart';

// The encoder changes and counts 32 modules at a time. These tests compare it with simple code that reads one module at
// a time.

/// Returns a bitmap with random pixels. Some of the pixels are not defined if [holes] is `true`.
Bitmap _randomBitmap(Random random, {bool holes = false}) {
  final bitmap = Bitmap(width: 1 + random.nextInt(100), height: 1 + random.nextInt(100));
  // A small value gives noise, and a large value gives long runs.
  final runLength = 1 + random.nextInt(8);
  var value = false;
  for (var i = 0; i < bitmap.width * bitmap.height; i++) {
    if (random.nextInt(runLength) == 0) value = !value;
    if (holes && random.nextInt(4) == 0) continue;
    bitmap.set(x: i % bitmap.width, y: i ~/ bitmap.width, v: value);
  }
  return bitmap;
}

List<String> _rowsOf(Bitmap bitmap) => [
  for (var y = 0; y < bitmap.height; y++)
    [for (var x = 0; x < bitmap.width; x++) bitmap.get(x: x, y: y) ? '1' : '0'].join(),
];

int _linePenalty(String line) {
  final runs = RegExp('0{5,}|1{5,}').allMatches(line).fold(0, (sum, run) => sum + run[0]!.length - 2);
  final finders = RegExp('(?=10111010000|00001011101)').allMatches(line).length;
  return runs + 40 * finders;
}

int _boxPenalty(List<String> rows) {
  var boxes = 0;
  for (var y = 0; y + 1 < rows.length; y++) {
    for (var x = 0; x + 1 < rows[y].length; x++) {
      final box = rows[y].substring(x, x + 2) + rows[y + 1].substring(x, x + 2);
      if (box == '0000' || box == '1111') boxes++;
    }
  }
  return 3 * boxes;
}

int _darkPenalty(List<String> rows) {
  final all = rows.join();
  final percent = 100 * '1'.allMatches(all).length / all.length;
  return 10 * max(0, (((percent - 50).abs() - 5) / 5 - 1e-9).ceil());
}

int _simplePenalty(Bitmap bitmap) {
  final rows = _rowsOf(bitmap);
  final lines = [...rows, ..._rowsOf(bitmap.transpose())];
  return lines.fold(0, (sum, line) => sum + _linePenalty(line)) + _boxPenalty(rows) + _darkPenalty(rows);
}

String _textOf(Random random, int length) => .fromCharCodes([
  for (var i = 0; i < length; i++) 32 + random.nextInt(95),
]);

void main() {
  test('the penalty is the same as the penalty of simple code', () {
    final random = Random(1);
    for (var i = 0; i < 300; i++) {
      final bitmap = _randomBitmap(random);
      expect(calculatePenalty(bitmap), _simplePenalty(bitmap), reason: '$bitmap');
    }
  });

  test('the penalty counts each finder-like pattern at each position', () {
    for (var x = 0; x < 60; x++) {
      final bitmap = Bitmap(width: 71, height: 1)..rectV(c: (x: 0, y: 0), size: (width: 71, height: 1), v: false);
      for (final dark in [0, 2, 3, 4, 6]) {
        bitmap.set(x: x + dark, y: 0, v: true);
      }
      expect(calculatePenalty(bitmap), _simplePenalty(bitmap), reason: 'x = $x');
    }
  });

  test('embed copies the same pixels as simple code', () {
    final random = Random(2);
    for (var i = 0; i < 300; i++) {
      final target = _randomBitmap(random, holes: true);
      final source = _randomBitmap(random, holes: true);
      final offset = (x: random.nextInt(target.width), y: random.nextInt(target.height));
      final expected = parseBitmap(target.toString());
      for (var y = 0; y < min(source.height, target.height - offset.y); y++) {
        for (var x = 0; x < min(source.width, target.width - offset.x); x++) {
          if (!source.isDefined(x: x, y: y)) continue;
          expected.set(
            x: x + offset.x,
            y: y + offset.y,
            v: source.get(x: x, y: y),
          );
        }
      }

      expect((target..embed(c: offset, src: source)).toString(), expected.toString());
    }
  });

  test('scale gives each pixel a block of pixels', () {
    final random = Random(3);
    for (var i = 0; i < 50; i++) {
      final source = _randomBitmap(random, holes: true);
      final factor = 1 + random.nextInt(4);
      final rows = [
        for (final row in _rowsOf(source))
          for (var j = 0; j < factor; j++) row.split('').map((pixel) => pixel * factor).join(),
      ];

      expect(_rowsOf(source.scale(factor: factor)), rows);
    }
  });

  test('the template for the search of a mask is equal to its transpose', () {
    for (var version = 1; version <= 40; version++) {
      final template = drawTemplate(version: version, ecc: .high, maskIdx: 5, test: true);
      expect(template.transpose().toString(), template.toString(), reason: 'version $version');
    }
  });

  test('the best mask has the lowest penalty of all the masks', () {
    final random = Random(4);
    for (final version in [1, 2, 6, 7, 14, 25, 40]) {
      final text = _textOf(random, 14 * version ~/ 2);
      final segment = Segment.encode(text, type: .byte, encoder: utf8ToBytes)!;
      final data = encodeBytes(segment, version: version, ecc: .medium);
      final penalties = [
        for (var mask = 0; mask < 8; mask++)
          _simplePenalty(drawQR(version: version, ecc: .medium, data: data, maskIdx: mask, test: true)),
      ];
      final best = drawQR(
        version: version,
        ecc: .medium,
        data: data,
        maskIdx: penalties.indexOf(penalties.reduce(min)),
      );

      expect(drawQRBest(version: version, ecc: .medium, data: data).toString(), best.toString());
    }
  });

  test('the error correction words of each size make a block with no errors', () {
    final random = Random(5);
    for (var words = 1; words <= 30; words++) {
      final data = Uint8List.fromList([0, 0, for (var i = 0; i < 40; i++) random.nextInt(256)]);
      final block = [...data, ...Rs(eccWords: words).encode(data)];
      for (var i = 0; i < words; i++) {
        expect(Gf.evalPoly(block, Gf.exp(x: i)), 0);
      }
    }
  });
}
