import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/bitmap_image.dart';
import 'package:pure_qr/src/code_layout.dart';
import 'package:pure_qr/src/image.dart';
import 'package:pure_qr/src/info.dart';

/// The width of the quiet zone that the standard needs, in modules.
const _standardBorder = 4;

/// The part of a QR code that a module belongs to.
///
/// A style must keep the modules of the function patterns easy to read: [finder], [separator], [alignment], [timing],
/// [format] and [version]. Only the modules of [data], [correction] and [remainder] can change their look freely.
enum QrModuleRole {
  /// One of the three large squares at the corners.
  finder,

  /// The light line around a finder pattern.
  separator,

  /// One of the small squares that help a decoder with a large code.
  alignment,

  /// The lines of alternate dark and light modules between the finder patterns.
  timing,

  /// The format information, which gives the error correction and the mask. It includes the module that is always dark.
  format,

  /// The version information of a code of version 7 or more.
  version,

  /// A bit of a data code word.
  data,

  /// A bit of an error correction code word.
  correction,

  /// A bit after the last code word.
  remainder,

  /// A module outside the code, in the quiet zone.
  quietZone,
}

/// The number of data code words and error correction code words of one block.
///
/// The error correction of a block can repair half as many code words as `correctionWords`, and no more.
typedef QrBlock = ({int dataWords, int correctionWords});

/// An encoded QR code: its modules, and the part of the code that each module belongs to.
///
/// `encodeQR` makes a [QrSymbol]. Use [toBitmap] for a plain black and white code, or give the symbol to a style.
final class QrSymbol {
  QrSymbol._(this._modules, {required this.version, required this.ecc, required this.mask});

  final Bitmap _modules;

  /// The roles and the code words of the modules. A code that only becomes a [Bitmap] does not need them.
  late final _SymbolLayout _layout = _SymbolLayout.of(version: version, ecc: ecc);

  /// The version of the code, from 1 to 40.
  final int version;

  /// The error correction level of the code.
  final ErrorCorrection ecc;

  /// The mask of the code, from 0 to 7.
  final int mask;

  /// The number of modules on each side of the code, with no quiet zone.
  int get size => _modules.width;

  /// The blocks of the code, in the order of the standard.
  List<QrBlock> get blocks => _layout.blocks;

  /// Returns `true` if the module at ([x], [y]) is dark. A module outside the code is light.
  bool isDark({required int x, required int y}) => _isInside(x, y) && _modules.get(x: x, y: y);

  /// Returns the part of the code that the module at ([x], [y]) belongs to.
  QrModuleRole roleAt({required int x, required int y}) => _isInside(x, y) ? _layout.roles[y * size + x] : .quietZone;

  /// Returns the index of the code word of the module at ([x], [y]), in the order of the modules in the code.
  ///
  /// Returns `null` if the module is not a bit of a data code word or an error correction code word.
  int? codeWordAt({required int x, required int y}) {
    final word = _isInside(x, y) ? _layout.words[y * size + x] : -1;
    return word < 0 ? null : word;
  }

  /// Returns the index in [blocks] of the block of the module at ([x], [y]), or `null` if [codeWordAt] is `null`.
  int? blockAt({required int x, required int y}) {
    final word = codeWordAt(x: x, y: y);
    return word == null ? null : _layout.blockOfWord[word];
  }

  /// Returns the code as a new [Bitmap], with a quiet zone of [border] modules, and [scale] pixels for each module.
  ///
  /// A negative [border] is 0, and a [scale] less than 1 is 1.
  Bitmap toBitmap({int border = 2, int scale = 1}) {
    final framed = _modules.border(size: math.max(0, border), v: false);
    return scale > 1 ? framed.scale(factor: scale) : framed;
  }

  /// Returns the code as an image that `QrDecoder` can read, with [scale] pixels for each module.
  ///
  /// The quiet zone of [border] modules has the width that the standard needs. For a code with colors, use `QrRaster`.
  QrImage toImage({int border = _standardBorder, int scale = 8}) =>
      imageOfBitmap(toBitmap(border: border, scale: scale));

  /// Returns the code as black and white SVG text, with a quiet zone of [border] modules.
  ///
  /// One unit of the drawing is one module. For a code with a style, use `QrSvg`.
  String toSvg({int border = _standardBorder}) => svgOfBitmap(toBitmap(border: border));

  bool _isInside(int x, int y) => x >= 0 && y >= 0 && x < size && y < size;
}

/// Returns the symbol of the [modules] of a code. The [modules] must have the size of [version], and no quiet zone.
QrSymbol symbolOf(Bitmap modules, {required int version, required ErrorCorrection ecc, required int mask}) =>
    ._(modules, version: version, ecc: ecc, mask: mask);

/// The role and the code word of each module, for one version and one error correction level.
final class _SymbolLayout {
  _SymbolLayout._({required this.roles, required this.words, required this.blockOfWord, required this.blocks});

  factory _SymbolLayout.of({required int version, required ErrorCorrection ecc}) =>
      _cache[(version, ecc)] ??= _create(version, ecc);

  static final Map<(int, ErrorCorrection), _SymbolLayout> _cache = {};

  /// The role of each module, row by row.
  final List<QrModuleRole> roles;

  /// The code word of each module, row by row, or -1 for a module that is not a bit of a code word.
  final Int16List words;

  /// The index of the block of each code word.
  final Uint8List blockOfWord;

  final List<QrBlock> blocks;

  static _SymbolLayout _create(int version, ErrorCorrection ecc) {
    final capacity = QrInfo.capacity(version: version, ecc: ecc);
    final blocks = [
      for (var i = 0; i < capacity.numBlocks; i++)
        (dataWords: capacity.blockLen + (i < capacity.shortBlocks ? 0 : 1), correctionWords: capacity.words),
    ];
    final grid = _functionRolesOf(version);
    final words = _wordsOf(version, grid, blocks);
    final roles = List<QrModuleRole>.unmodifiable(grid.roles.map((role) => role ?? .format));
    return ._(roles: roles, words: words, blockOfWord: _blockOfWords(blocks), blocks: blocks);
  }
}

/// The roles of the modules of one code, row by row. A module with no role yet is `null`.
final class _RoleGrid {
  _RoleGrid(this.size) : roles = List.filled(size * size, null);

  final int size;
  final List<QrModuleRole?> roles;

  bool isFree(int x, int y) => roles[y * size + x] == null;

  /// Gives [role] to each free module of the square of [length] modules at ([x0], [y0]).
  void fill({required int x0, required int y0, required int length, required QrModuleRole role}) {
    for (var y = math.max(0, y0); y < math.min(size, y0 + length); y++) {
      for (var x = math.max(0, x0); x < math.min(size, x0 + length); x++) {
        if (isFree(x, y)) roles[y * size + x] = role;
      }
    }
  }
}

/// Returns the roles of the function patterns. The other modules are free.
_RoleGrid _functionRolesOf(int version) {
  final grid = _RoleGrid(QrInfo.size(version: version));
  final size = grid.size;
  for (final (x, y) in [(0, 0), (size - 7, 0), (0, size - 7)]) {
    grid
      ..fill(x0: x, y0: y, length: 7, role: .finder)
      ..fill(x0: x == 0 ? 0 : x - 1, y0: y == 0 ? 0 : y - 1, length: 8, role: .separator);
  }
  final positions = QrInfo.alignmentPatterns(version: version);
  for (final y in positions) {
    for (final x in positions) {
      if (grid.isFree(x, y)) grid.fill(x0: x - 2, y0: y - 2, length: 5, role: .alignment);
    }
  }
  for (var i = 0; i < size; i++) {
    grid
      ..fill(x0: i, y0: 6, length: 1, role: .timing)
      ..fill(x0: 6, y0: i, length: 1, role: .timing);
  }
  return grid;
}

/// Gives a role to the modules of the code words and of the information, and returns the code word of each module.
Int16List _wordsOf(int version, _RoleGrid grid, List<QrBlock> blocks) {
  final layout = CodeLayout.of(version: version);
  final size = grid.size;
  final words = Int16List(size * size)..fillRange(0, size * size, -1);
  final dataWords = blocks.fold(0, (sum, block) => sum + block.dataWords);
  final allWords = blocks.fold(dataWords, (sum, block) => sum + block.correctionWords);
  final bitsPerRow = 32 * layout.template.wordsPerRow;
  for (final (bit, position) in layout.positions.indexed) {
    final index = (position ~/ bitsPerRow) * size + position % bitsPerRow;
    final word = bit >> 3;
    grid.roles[index] = word < dataWords ? .data : (word < allWords ? .correction : .remainder);
    if (word < allWords) words[index] = word;
  }
  _fillInformation(grid);
  return words;
}

/// Gives the role [QrModuleRole.version] or [QrModuleRole.format] to each free module.
void _fillInformation(_RoleGrid grid) {
  final size = grid.size;
  for (var i = 0; i < grid.roles.length; i++) {
    final (x, y) = (i % size, i ~/ size);
    final isVersion = (x >= size - 11 && y < 6) || (y >= size - 11 && x < 6);
    grid.roles[i] ??= isVersion ? .version : .format;
  }
}

/// Returns the block of each code word, with the order of the words in the code: the data words of the blocks in turn,
/// and then their error correction words in turn.
Uint8List _blockOfWords(List<QrBlock> blocks) {
  final result = <int>[];
  for (final lengthOf in [(QrBlock b) => b.dataWords, (QrBlock b) => b.correctionWords]) {
    final longest = blocks.map(lengthOf).reduce(math.max);
    for (var i = 0; i < longest; i++) {
      for (final (index, block) in blocks.indexed) {
        if (i < lengthOf(block)) result.add(index);
      }
    }
  }
  return Uint8List.fromList(result);
}
