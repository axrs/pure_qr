import 'dart:typed_data';

import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/masks.dart';
import 'package:pure_qr/src/template.dart';

/// The parts of a code that are the same for each code of a version.
///
/// The layout of version 40 needs 140 kB. The layouts of all the versions need less than 3 MB.
final class CodeLayout {
  /// Returns the layout of [version]. The first call for a version creates it.
  factory CodeLayout.of({required int version}) => _layouts[version] ??= _create(version);

  CodeLayout._({required this.template}) : positions = dataPositionsOf(template);

  static final Map<int, CodeLayout> _layouts = {};

  static CodeLayout _create(int version) {
    // With `test`, the template is the same for all the levels and masks, and it is equal to its transpose.
    final template = drawTemplate(version: version, ecc: .low, maskIdx: 0, test: true);
    return ._(template: template);
  }

  /// The function patterns, with light modules for the format and the version. Do not change it.
  final Bitmap template;

  /// The positions of the data modules. See [dataPositionsOf].
  final Uint16List positions;

  /// The data modules that each mask inverts.
  late final List<Uint32List> rowMasks = rowMasksOf(template);

  /// The same as [rowMasks], for the transpose of a code. Only the search for the best mask needs it.
  late final List<Uint32List> columnMasks = columnMasksOf(template);
}

/// Returns the position of each data module of [template] in the order of the zigzag (ISO/IEC 18004:2024 §7.7.3).
///
/// A position is the index of a bit in the packed words of the bitmap: the index of the word, and then 5 bits for the
/// module in the word.
Uint16List dataPositionsOf(Bitmap template) {
  final size = template.height;
  final bitsPerRow = 32 * template.wordsPerRow;
  final positions = Uint16List(size * size);
  var count = 0;
  var up = true;
  for (var right = size - 1; right > 0; right -= 2) {
    // The column 6 has a timing pattern.
    if (right == 6) right = 5;
    for (var i = 0; i < size; i++) {
      final y = up ? size - 1 - i : i;
      if (!template.isDefined(x: right, y: y)) positions[count++] = y * bitsPerRow + right;
      if (!template.isDefined(x: right - 1, y: y)) positions[count++] = y * bitsPerRow + right - 1;
    }
    up = !up;
  }
  // This is a copy, and not a view. See the note about views in GUIDELINES.md.
  return positions.sublist(0, count);
}
