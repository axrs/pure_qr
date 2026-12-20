import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_qr/src/debug.dart';
import 'package:pure_qr/src/transpose.dart';

/// A position in a [Bitmap]: the column `x` and the row `y`.
typedef BitmapPoint = ({int x, int y});

/// The size of an area in a [Bitmap], in modules or pixels.
typedef BitmapSize = ({int width, int height});

/// A rectangle that is fully in a bitmap.
typedef _Area = ({int x, int y, int width, int height});

/// A boolean or null (undefined in JS) value for a pixel:
/// `true` = black (foreground), `false` = white (background),
/// `null` = not written.
typedef DrawValue = bool?;

/// A function that determines a pixel value based on its coordinates and current value.
typedef DrawFn = DrawValue Function(BitmapPoint c, DrawValue curr);

/// A function that reads a pixel value.
typedef ReadFn = void Function(BitmapPoint c, DrawValue curr);

/// Internal utility functions.
int _mod(int a, int b) {
  final result = a % b;
  return result >= 0 ? result : b + result;
}

int _bitMask(int x) => (1 << (x & 31)) & 0xFFFFFFFF;

int _rangeMask(int shift, int len) {
  if (len == 0) return 0;
  if (len == 32) return 0xFFFFFFFF;
  return (((1 << len) - 1) << shift) & 0xFFFFFFFF;
}

/// Mutable monochrome bitmap used as the internal QR representation.
///
/// Pixels are tri-state ([DrawValue]): black, white, or undefined. Values
/// are stored as packed 32-bit words for fast word-level operations.
class Bitmap {
  /// Creates a bitmap of [width] x [height] pixels, all initially undefined.
  ///
  /// When [data] is provided, it must be a `height`-long list of
  /// `width`-long rows used to initialize the pixels.
  ///
  /// Throws an [ArgumentError] if the dimensions are not positive or if
  /// [data] does not match them.
  Bitmap({required int width, required int height, List<List<DrawValue>>? data})
    : _width = width,
      _height = height,
      _words = (width + 31) ~/ 32,
      _fullWords = width ~/ 32,
      _tailMask = _rangeMask(0, (width % 32 == 0) ? 32 : width % 32),
      _value = Uint32List(((width + 31) ~/ 32) * height),
      _defined = Uint32List(((width + 31) ~/ 32) * height) {
    if (width <= 0 || height <= 0) {
      throw ArgumentError('Bitmap: dimensions must be positive');
    }
    if (data != null) {
      if (data.length != height) {
        throw ArgumentError('Bitmap: data height mismatch');
      }
      for (var y = 0; y < height; y++) {
        final row = data[y];
        if (row.length != width) {
          throw ArgumentError('Bitmap: data width mismatch at y=$y');
        }
        for (var x = 0; x < width; x++) {
          set(x: x, y: y, v: row[x]);
        }
      }
    }
  }

  /// Parses a bitmap from an ASCII representation, the inverse of
  /// [toString]: `'X'` = black, `' '` = white, `'?'` = undefined.
  ///
  /// Leading and trailing newlines are ignored. Throws an [ArgumentError]
  /// on inconsistent row widths or unknown symbols.
  factory Bitmap.fromString(String s) {
    final trimmed = s.replaceAll(RegExp(r'^\n+|\n+$'), '');
    final lines = trimmed.split('\n');
    final height = lines.length;
    final width = height > 0 ? lines[0].length : 0;
    final rows = <List<DrawValue>>[];
    for (final line in lines) {
      if (line.length != width) {
        throw ArgumentError('Bitmap.fromString: inconsistent row widths');
      }
      rows.add(
        line.split('').map((c) {
          if (c == 'X') return true;
          if (c == ' ') return false;
          if (c == '?') return null;
          throw ArgumentError('Bitmap.fromString: unknown symbol=$c');
        }).toList(),
      );
    }
    return Bitmap(width: width, height: height, data: rows.isEmpty ? null : rows);
  }

  /// Re-initializes the bitmap with new dimensions, reusing its internal
  /// buffers if they are large enough. Otherwise, allocates new ones.
  void reset({required int width, required int height}) {
    if (width <= 0 || height <= 0) {
      throw ArgumentError('Bitmap: dimensions must be positive');
    }

    final wordsPerRow = (width + 31) ~/ 32;
    final totalWords = wordsPerRow * height;

    if (totalWords > _value.length) {
      _value = Uint32List(totalWords);
      _defined = Uint32List(totalWords);
    } else {
      _value.fillRange(0, totalWords, 0);
      _defined.fillRange(0, totalWords, 0);
    }

    _width = width;
    _height = height;
    _words = wordsPerRow;
    _fullWords = width ~/ 32;
    _tailMask = _rangeMask(0, (width % 32 == 0) ? 32 : width % 32);
  }

  /// Width in pixels.
  int get width => _width;
  int _width;

  /// Height in pixels.
  int get height => _height;
  int _height;

  Uint32List _defined;
  Uint32List _value;
  int _words;
  int _fullWords;
  int _tailMask;

  /// Number of 32-bit words per row in the packed representation.
  int get wordsPerRow => _words;

  /// Packed value bits (word-level access for performance-critical code).
  Uint32List get valueWords => _value;

  /// Packed defined bits (word-level access for performance-critical code).
  Uint32List get definedWords => _defined;

  /// Mask of valid bits in the last word of each row.
  int get tailMask => _tailMask;

  /// Returns the length of the horizontal run of pixels equal to [v]
  /// starting at ([x], [y]) and not extending past [xEnd] (exclusive).
  ///
  /// Uses word-level scanning: undefined pixels read as `false`, matching
  /// the semantics of [get].
  int scanRun({required int x, required int y, required int xEnd, required bool v}) {
    if (x >= xEnd) return 0;
    final rowBase = y * _words;
    var wi = x >> 5;
    var bit = x & 31;
    final lastWord = (xEnd - 1) >> 5;
    while (true) {
      // Bits equal to `v` become 1; invert for white runs.
      var w = _value[rowBase + wi];
      if (!v) w = ~w & 0xFFFFFFFF;
      // Mismatch bits at or after `bit`.
      final mism = ~w & 0xFFFFFFFF & (0xFFFFFFFF << bit);
      if (mism != 0) {
        final end = (wi << 5) + ((mism & -mism).bitLength - 1);
        final capped = end < xEnd ? end : xEnd;
        return capped - x;
      }
      if (wi == lastWord) return xEnd - x;
      wi++;
      bit = 0;
    }
  }

  /// Returns a bitmap with every pixel defined and inverted
  /// (undefined pixels read as white and become black).
  Bitmap negated() {
    final res = Bitmap(width: width, height: height);
    final rv = res._value;
    final rd = res._defined;
    for (var y = 0; y < height; y++) {
      final base = y * _words;
      for (var i = 0; i < _fullWords; i++) {
        rv[base + i] = ~_value[base + i] & 0xFFFFFFFF;
        rd[base + i] = 0xFFFFFFFF;
      }
      if (_fullWords < _words) {
        rv[base + _fullWords] = ~_value[base + _fullWords] & _tailMask;
        rd[base + _fullWords] = _tailMask;
      }
    }
    return res;
  }

  /// Returns `true` if ([x], [y]) lies within the bitmap bounds.
  bool isInside({required int x, required int y}) {
    return x >= 0 && x < width && y >= 0 && y < height;
  }

  int _wordIndex(int x, int y) => y * _words + (x >> 5);

  /// Returns `true` if the pixel at ([x], [y]) has been written.
  bool isDefined({required int x, required int y}) {
    final wi = _wordIndex(x, y);
    final m = _bitMask(x);
    return (_defined[wi] & m) != 0;
  }

  /// Returns the pixel value at ([x], [y]); undefined pixels read as `false`.
  bool get({required int x, required int y}) {
    final wi = _wordIndex(x, y);
    final m = _bitMask(x);
    return (_value[wi] & m) != 0;
  }

  void _maskWord(int wi, int mask, bool v) {
    _defined[wi] |= mask;
    if (v) {
      _value[wi] |= mask;
    } else {
      _value[wi] &= ~mask;
    }
  }

  /// Sets the pixel at ([x], [y]) to [v]; a `null` value is a no-op.
  void set({required int x, required int y, required DrawValue v}) {
    if (v == null) return;
    _maskWord(_wordIndex(x, y), _bitMask(x), v);
  }

  void _fillArea(_Area area, {required bool v}) {
    final (:x, :y, :width, :height) = area;
    if (width <= 0) return;
    final last = x + width - 1;
    for (var row = y; row < y + height; row++) {
      _fillRow(_wordIndex(x, row), _wordIndex(last, row), from: x & 31, to: last & 31, v: v);
    }
  }

  /// Fills the pixels between the bit [from] of the word [first] and the bit [to] of the word [last].
  void _fillRow(int first, int last, {required int from, required int to, required bool v}) {
    if (first == last) return _maskWord(first, _rangeMask(from, to - from + 1), v);
    _maskWord(first, _rangeMask(from, 32 - from), v);
    for (var i = first + 1; i < last; i++) {
      _defined[i] = 0xFFFFFFFF;
      _value[i] = v ? 0xFFFFFFFF : 0;
    }
    _maskWord(last, _rangeMask(0, to + 1), v);
  }

  /// Applies [fn] to every pixel of the rectangle at [c] of [size],
  /// clipped to the bitmap; coordinates wrap modulo the dimensions.
  void rectFn({required BitmapPoint c, required BitmapSize size, required DrawFn? fn}) {
    _rect(c: c, size: size, fn: fn, v: null);
  }

  /// Fills the rectangle at [c] of [size] with the constant value [v],
  /// clipped to the bitmap; coordinates wrap modulo the dimensions.
  void rectV({required BitmapPoint c, required BitmapSize size, required DrawValue? v}) {
    _rect(c: c, size: size, fn: null, v: v);
  }

  void _rect({required BitmapPoint c, required BitmapSize size, required DrawFn? fn, required DrawValue? v}) {
    assert(fn != null || v != null, 'A DrawFn OR DrawValue IS required');
    final area = _clip(c, size);
    if (v != null) _fillArea(area, v: v);
    if (fn != null) _drawArea(area, fn);
  }

  /// Returns the part of a rectangle that is in the bitmap.
  _Area _clip(BitmapPoint c, BitmapSize size) {
    final x = _mod(c.x, width);
    final y = _mod(c.y, height);
    return (x: x, y: y, width: math.min(size.width, width - x), height: math.min(size.height, height - y));
  }

  void _drawArea(_Area area, DrawFn fn) {
    for (var row = 0; row < area.height; row++) {
      for (var column = 0; column < area.width; column++) {
        final x = area.x + column;
        final y = area.y + row;
        set(
          x: x,
          y: y,
          v: fn((x: column, y: row), get(x: x, y: y)),
        );
      }
    }
  }

  /// Copies all defined pixels of [src] into this bitmap at offset [c],
  /// clipped to the bitmap; coordinates wrap modulo the dimensions.
  void embed({required BitmapPoint c, required Bitmap src}) {
    final area = _clip(c, (width: src.width, height: src.height));
    for (var row = 0; row < area.height; row++) {
      _embedRow(src, srcY: row, x: area.x, y: area.y + row, width: area.width);
    }
  }

  /// Copies the first [width] pixels of a row of [src], one word at a time, to the position ([x], [y]).
  void _embedRow(Bitmap src, {required int srcY, required int x, required int y, required int width}) {
    final from = srcY * src._words;
    final to = _wordIndex(x, y);
    final shift = x & 31;
    for (var i = 0; i * 32 < width; i++) {
      final defined = src._defined[from + i] & _rangeMask(0, math.min(32, width - i * 32));
      final value = src._value[from + i] & defined;
      _writeWord(to + i, mask: (defined << shift) & 0xFFFFFFFF, value: (value << shift) & 0xFFFFFFFF);
      if (shift == 0) continue;
      // The other pixels go to the next word. This word is in the row, because the caller clips the width.
      final rest = defined >> (32 - shift);
      if (rest != 0) _writeWord(to + i + 1, mask: rest, value: value >> (32 - shift));
    }
  }

  void _writeWord(int index, {required int mask, required int value}) {
    _defined[index] |= mask;
    _value[index] = (_value[index] & ~mask) | value;
  }

  /// Returns a new bitmap with rows and columns swapped.
  Bitmap transpose() {
    final res = Bitmap(width: height, height: width);
    transposeWords(_value, width: width, height: height, out: res._value);
    transposeWords(_defined, width: width, height: height, out: res._defined);
    return res;
  }

  /// Returns a new bitmap enlarged by the integer [factor], where each
  /// pixel becomes a `factor` x `factor` block.
  ///
  /// Throws an [ArgumentError] if [factor] is not positive.
  Bitmap scale({required int factor}) {
    qrLog(() => 'Bitmap.scale(factor: $factor)');
    if (factor <= 0) throw ArgumentError('factor must be positive');
    final res = Bitmap(width: width * factor, height: height * factor)
      .._fillArea((x: 0, y: 0, width: width * factor, height: height * factor), v: false);
    for (var y = 0; y < height; y++) {
      var x = 0;
      while (x < width) {
        x += scanRun(x: x, y: y, xEnd: width, v: false);
        final run = scanRun(x: x, y: y, xEnd: width, v: true);
        res._fillArea((x: x * factor, y: y * factor, width: run * factor, height: factor), v: true);
        x += run;
      }
    }
    return res;
  }

  /// Returns a new bitmap with a border of [size] pixels of value [v]
  /// added on all sides.
  Bitmap border({required int size, required DrawValue v}) {
    qrLog(() => 'Bitmap.border(size: $size, value: $v)');
    final res = Bitmap(width: width + 2 * size, height: height + 2 * size);
    if (v != null) res.rectV(c: (x: 0, y: 0), size: (width: res.width, height: res.height), v: v);
    res.embed(c: (x: size, y: size), src: this);
    return res;
  }

  /// Returns a square [size] x [size] copy of the region starting at
  /// ([offset], [offset]).
  Bitmap rectSlice({required int offset, required int size}) {
    final res = Bitmap(width: size, height: size);
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        if (isDefined(x: x + offset, y: y + offset)) {
          res.set(
            x: x,
            y: y,
            v: get(x: x + offset, y: y + offset),
          );
        }
      }
    }
    return res;
  }

  /// Applies [fn] along a horizontal line starting at [c] of length [len];
  /// a [len] of -1 extends to the right edge.
  void hLineFn({required BitmapPoint c, required int len, required DrawFn fn}) {
    _hLine(c: c, len: len, fn: fn, v: null);
  }

  /// Draws a horizontal line of constant value [v] starting at [c] of
  /// length [len]; a [len] of -1 extends to the right edge.
  void hLineV({required BitmapPoint c, required int len, required DrawValue v}) {
    _hLine(c: c, len: len, fn: null, v: v);
  }

  void _hLine({required BitmapPoint c, required int len, required DrawFn? fn, required DrawValue? v}) {
    assert(fn != null || v != null, 'DrawFn OR a DrawValue is required');
    final x = _mod(c.x, width);
    final y = _mod(c.y, height);
    final actualLen = (len == -1) ? width - x : math.min(len, width - x);
    for (var i = 0; i < actualLen; i++) {
      final curX = x + i;
      DrawValue val;
      if (fn != null) {
        final currVal = isDefined(x: curX, y: y) ? get(x: curX, y: y) : null;
        val = fn((x: curX, y: y), currVal);
      } else {
        val = v;
      }
      set(x: curX, y: y, v: val);
    }
  }

  /// Applies [fn] along a vertical line starting at [c] of length [len];
  /// a [len] of -1 extends to the bottom edge.
  void vLineFn({required BitmapPoint c, required int len, required DrawFn fn}) {
    vLine(c: c, len: len, fn: fn, v: null);
  }

  /// Draws a vertical line of constant value [v] starting at [c] of
  /// length [len]; a [len] of -1 extends to the bottom edge.
  void vLineV({required BitmapPoint c, required int len, required DrawValue v}) {
    vLine(c: c, len: len, fn: null, v: v);
  }

  /// Draws a vertical line starting at [c] of length [len] using either a
  /// per-pixel function [fn] or a constant value [v] (exactly one required);
  /// a [len] of -1 extends to the bottom edge.
  void vLine({required BitmapPoint c, required int len, required DrawFn? fn, required DrawValue? v}) {
    assert(fn != null || v != null, 'DrawFn OR DrawValue is required');
    final x = _mod(c.x, width);
    final y = _mod(c.y, height);
    final actualLen = (len == -1) ? height - y : math.min(len, height - y);
    for (var i = 0; i < actualLen; i++) {
      final curY = y + i;
      DrawValue val;
      if (fn != null) {
        final currVal = isDefined(x: x, y: curY) ? get(x: x, y: curY) : null;
        val = fn((x: x, y: curY), currVal);
      } else {
        val = v;
      }
      set(x: x, y: curY, v: val);
    }
  }

  /// Returns an ASCII representation, the inverse of [Bitmap.fromString]:
  /// `'X'` = black, `' '` = white, `'?'` = undefined.
  @override
  String toString() {
    final sb = StringBuffer();
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        if (!isDefined(x: x, y: y)) {
          sb.write('?');
        } else {
          sb.write(get(x: x, y: y) ? 'X' : ' ');
        }
      }
      if (y < height - 1) sb.write('\n');
    }
    return sb.toString();
  }

  /// Returns an ASCII representation of the bitmap using block characters.
  /// Matches the reference implementation's `toASCII` method.
  String toASCII() {
    final sb = StringBuffer();
    for (var y = 0; y < height; y += 2) {
      for (var x = 0; x < width; x++) {
        final first = get(x: x, y: y);
        final second = !(y + 1 >= height) && get(x: x, y: y + 1);
        if (!first && !second) {
          sb.write('█');
        } else if (!first && second) {
          sb.write('▀');
        } else if (first && !second) {
          sb.write('▄');
        } else {
          sb.write(' ');
        }
      }
      sb.write('\n');
    }
    return sb.toString();
  }

  /// Invokes [callback] with the length of each run of equal-valued pixels
  /// in row [y], scanning left to right.
  void getRuns(int y, void Function(int len) callback) {
    var cur = false;
    var len = 0;
    for (var x = 0; x < width; x++) {
      final val = get(x: x, y: y);
      if (val == cur) {
        len++;
      } else {
        if (len > 0) callback(len);
        cur = val;
        len = 1;
      }
    }
    if (len > 0) callback(len);
  }

  /// Returns the number of 2x2 blocks of same-valued pixels whose top-left
  /// corner lies in row [y] (used for QR mask penalty scoring).
  int countBoxes2x2(int y) {
    var count = 0;
    for (var x = 0; x < width - 1; x++) {
      final v = get(x: x, y: y);
      if (v == get(x: x + 1, y: y) && v == get(x: x, y: y + 1) && v == get(x: x + 1, y: y + 1)) {
        count++;
      }
    }
    return count;
  }

  /// Returns how many times the [len]-bit patterns [p1] or [p2] occur in
  /// row [y] (used for QR mask penalty scoring).
  int countPatternInRow(int y, int len, int p1, int p2) {
    var count = 0;
    var bits = 0;
    for (var x = 0; x < width; x++) {
      bits = ((bits << 1) | (get(x: x, y: y) ? 1 : 0)) & ((1 << len) - 1);
      if (x >= len - 1 && (bits == p1 || bits == p2)) {
        count++;
      }
    }
    return count;
  }

  /// Returns the number of defined dark modules.
  int popcnt() {
    var count = 0;
    // After a `reset`, the buffer can be longer than the bitmap, with old words at its end.
    for (var i = 0; i < _words * _height; i++) {
      var v = _value[i] & _defined[i];
      // Fast popcount for 32-bit integer
      v = v - ((v >> 1) & 0x55555555);
      v = (v & 0x33333333) + ((v >> 2) & 0x33333333);
      count += (((v + (v >> 4)) & 0x0F0F0F0F) * 0x01010101 >> 24) & 0xFF;
    }
    return count;
  }
}
