import 'dart:math' as math;
import 'dart:typed_data';
import 'package:dart_pmqr/src/bitmap.dart';
import 'package:dart_pmqr/src/debug.dart';
import 'package:dart_pmqr/src/info.dart';

/// A mask condition: returns `true` if the module at ([x], [y]) should be
/// inverted.
typedef MaskPattern = bool Function(int x, int y);

/// The eight QR mask patterns (ISO/IEC 18004:2024 §7.8.2 Table 10),
/// indexed by mask pattern reference 0..7.
final List<MaskPattern> patterns = [
  (x, y) => (x + y).isEven,
  (x, y) => y.isEven,
  (x, y) => x % 3 == 0,
  (x, y) => (x + y) % 3 == 0,
  (x, y) => (y ~/ 2 + x ~/ 3).isEven,
  (x, y) => ((x * y) % 2) + ((x * y) % 3) == 0,
  (x, y) => (((x * y) % 2) + ((x * y) % 3)).isEven,
  (x, y) => (((x + y) % 2) + ((x * y) % 3)).isEven,
];

/// Draws the function patterns of a QR code: finder, alignment, and timing
/// patterns plus format and version information.
///
/// Data modules are left undefined so [zigzag] can identify them. When
/// [test] is `true`, format/version bits are drawn as reserved (all white)
/// placeholders for mask penalty evaluation.
Bitmap drawTemplate({
  required int version,
  required ErrorCorrection ecc,
  required int maskIdx,
  bool test = false,
}) {
  final size = QrInfo.size(version: version);
  var b = Bitmap(width: size + 2, height: size + 2);

  // Finder patterns
  final finder = (Bitmap(width: 3, height: 3)..rectV(c: (x: 0, y: 0), size: (width: 3, height: 3), v: true))
      .border(size: 1, v: false)
      .border(size: 1, v: true)
      .border(size: 1, v: false);

  b = b
    ..embed(c: (x: 0, y: 0), src: finder) // top left
    ..embed(c: (x: b.width - finder.width, y: 0), src: finder) // top right
    ..embed(c: (x: 0, y: b.height - finder.height), src: finder); // bottom left

  b = b.rectSlice(offset: 1, size: size);

  // Alignment patterns
  final align = (Bitmap(
    width: 1,
    height: 1,
  )..rectV(c: (x: 0, y: 0), size: (width: 1, height: 1), v: true)).border(size: 1, v: false).border(size: 1, v: true);

  final alignPos = QrInfo.alignmentPatterns(version: version);
  for (final y in alignPos) {
    for (final x in alignPos) {
      if (b.isDefined(x: x, y: y)) continue;
      b.embed(c: (x: x - 2, y: y - 2), src: align);
    }
  }

  // Timing patterns
  b = b
    ..hLineFn(
      c: (x: 0, y: 6),
      len: -1,
      fn: (p, curr) => b.isDefined(x: p.x, y: 6) ? null : p.x.isEven,
    )
    ..vLineFn(
      c: (x: 6, y: 0),
      len: -1,
      fn: (p, curr) => b.isDefined(x: 6, y: p.y) ? null : p.y.isEven,
    );

  // Format information
  {
    final bits = QrInfo.formatBits(ecc: ecc, maskIdx: maskIdx);
    bool getBit(int i) => !test && ((bits >> i) & 1) == 1;

    // vertical
    for (var i = 0; i < 6; i++) {
      b.set(x: 8, y: i, v: getBit(i));
    }
    for (var i = 6; i < 8; i++) {
      b.set(x: 8, y: i + 1, v: getBit(i));
    }
    for (var i = 8; i < 15; i++) {
      b.set(x: 8, y: size - 15 + i, v: getBit(i));
    }

    // horizontal
    for (var i = 0; i < 8; i++) {
      b.set(x: size - i - 1, y: 8, v: getBit(i));
    }
    for (var i = 8; i < 9; i++) {
      b.set(x: 15 - i, y: 8, v: getBit(i));
    }
    for (var i = 9; i < 15; i++) {
      b.set(x: 15 - i - 1, y: 8, v: getBit(i));
    }

    b.set(x: 8, y: size - 8, v: !test);
  }

  // Version information
  if (version >= 7) {
    final bits = QrInfo.versionBits(version: version);
    for (var i = 0; i < 18; i++) {
      final bit = !test && ((bits >> i) & 1) == 1;
      final x = i ~/ 3;
      final y = (i % 3) + size - 8 - 3;
      b
        ..set(x: y, y: x, v: bit)
        ..set(x: x, y: y, v: bit);
    }
  }

  return b;
}

/// Walks the data modules of template [tpl] in the QR zigzag placement
/// order (ISO/IEC 18004:2024 §7.7.3), skipping defined function modules.
///
/// Invokes [fn] for each data module with its coordinates and the value of
/// mask pattern [maskIdx] at that position.
void zigzag({
  required Bitmap tpl,
  required int maskIdx,
  required void Function(int x, int y, bool mask) fn,
}) {
  final size = tpl.height;
  final pattern = patterns[maskIdx];
  var dir = -1;
  var y = size - 1;

  for (var xOffset = size - 1; xOffset > 0; xOffset -= 2) {
    if (xOffset == 6) xOffset = 5;
    for (; ; y += dir) {
      for (var j = 0; j < 2; j++) {
        final x = xOffset - j;
        if (tpl.isDefined(x: x, y: y)) continue;
        fn(x, y, pattern(x, y));
      }
      if (y + dir < 0 || y + dir >= size) break;
    }
    dir = -dir;
  }
}

/// Draws a complete QR code bitmap from encoded [data] (see `encodeBytes`)
/// using mask pattern [maskIdx].
///
/// When [test] is `true`, format/version bits are left blank for mask
/// penalty evaluation. Throws an [Exception] if [data] does not fill the
/// symbol exactly.
Bitmap drawQR({
  required int version,
  required ErrorCorrection ecc,
  required Uint8List data,
  required int maskIdx,
  bool test = false,
}) {
  qrLog(() => 'drawQR(version: $version, ecc: $ecc, mask: $maskIdx)');
  final b = drawTemplate(version: version, ecc: ecc, maskIdx: maskIdx, test: test);
  var i = 0;
  final need = 8 * data.length;

  zigzag(
    tpl: b,
    maskIdx: maskIdx,
    fn: (x, y, mask) {
      var value = false;
      if (i < need) {
        value = ((data[i ~/ 8] >> (7 - (i % 8))) & 1) != 0;
        i++;
      }
      b.set(x: x, y: y, v: value != mask);
    },
  );

  if (i != need) throw Exception('QR: bytes left after draw');
  return b;
}

/// Calculates the mask penalty score of bitmap [b] per ISO/IEC 18004:2024
/// §7.8.3: adjacent same-color runs, 2x2 blocks, finder-like patterns, and
/// dark-module proportion. Lower is better.
int calculatePenalty(Bitmap b) {
  final width = b.width;
  final height = b.height;
  final transposed = b.transpose();

  var adjacent = 0;
  for (var y = 0; y < height; y++) {
    b.getRuns(y, (len) {
      if (len >= 5) adjacent += 3 + (len - 5);
    });
  }
  for (var y = 0; y < width; y++) {
    transposed.getRuns(y, (len) {
      if (len >= 5) adjacent += 3 + (len - 5);
    });
  }

  var box = 0;
  for (var y = 0; y < height - 1; y++) {
    box += 3 * b.countBoxes2x2(y);
  }

  final finderPattern = [true, false, true, true, true, false, true];
  final lightPattern = [false, false, false, false];

  final p1List = [...finderPattern, ...lightPattern];
  final p2List = [...lightPattern, ...finderPattern];

  final p1 = int.parse(p1List.map((e) => e ? '1' : '0').join(), radix: 2);
  final p2 = int.parse(p2List.map((e) => e ? '1' : '0').join(), radix: 2);
  final pLen = p1List.length;

  var finder = 0;
  for (var y = 0; y < height; y++) {
    finder += 40 * b.countPatternInRow(y, pLen, p1, p2);
  }
  for (var y = 0; y < width; y++) {
    finder += 40 * transposed.countPatternInRow(y, pLen, p1, p2);
  }

  var darkPixels = 0;
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      if (b.get(x: x, y: y)) darkPixels++;
    }
  }

  final total = width * height;
  final darkSteps = (((darkPixels * 100 - total * 50).abs() - total * 5).toDouble() / (total * 5)).ceil();
  final darkPenalty = 10 * math.max(0, darkSteps);

  return (adjacent + box + finder + darkPenalty).toInt();
}

/// Draws a complete QR code bitmap, selecting the mask pattern with the
/// lowest [calculatePenalty] score when [maskIdx] is `null`.
Bitmap drawQRBest({
  required int version,
  required ErrorCorrection ecc,
  required Uint8List data,
  int? maskIdx,
}) {
  var newMaskIdx = maskIdx;
  if (newMaskIdx == null) {
    qrLog(() => 'drawQRBest: searching for best mask (version: $version, ecc: $ecc)');
    var bestScore = double.infinity;
    var bestMask = 0;
    for (var m = 0; m < 8; m++) {
      final score = calculatePenalty(drawQR(version: version, ecc: ecc, data: data, maskIdx: m, test: true)).toDouble();
      if (score < bestScore) {
        bestScore = score;
        bestMask = m;
      }
    }
    newMaskIdx = bestMask;
  }
  return drawQR(version: version, ecc: ecc, data: data, maskIdx: newMaskIdx);
}
