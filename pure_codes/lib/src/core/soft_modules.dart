import 'dart:math' as math;
import 'dart:typed_data';

/// The distance from a module to the edge of the window for its threshold, in modules.
const _radius = 3;

/// The colors of the modules of a code, with their certainty.
///
/// A value is positive for a dark module and negative for a light module. A clear module has the value 1 or -1.
final class SoftModules {
  /// Compares each brightness of [values] with the modules around it.
  ///
  /// The scrambler makes half of the modules dark, thus each window has dark and light modules.
  factory SoftModules.of(Float32List values, {required int size, required bool isInverted}) {
    final modules = SoftModules._(size, isInverted ? -1 : 1);
    for (var y = 0, i = 0; y < size; y++) {
      for (var x = 0; x < size; x++, i++) {
        final (:dark, :light) = _levelsAround(values, size: size, x: x, y: y);
        modules._middles[i] = (dark + light) / 2;
        modules._halves[i] = math.max(1, (light - dark) / 2);
        modules.colors[i] = modules.colorOf(i, values[i]);
      }
    }
    return modules;
  }

  SoftModules._(this.size, this.sign)
    : colors = Float32List(size * size),
      _middles = Float32List(size * size),
      _halves = Float32List(size * size);

  /// The number of modules on a side.
  final int size;

  /// The color of each module, row by row.
  final Float32List colors;

  /// The sign of the color: 1 for a normal code, and -1 for a light code on a dark background.
  final int sign;

  /// The brightness between dark and light near each module.
  final Float32List _middles;

  /// Half of the difference between dark and light near each module.
  final Float32List _halves;

  /// Returns the color of [brightness] at the position of the module [index].
  double colorOf(int index, double brightness) => sign * (_middles[index] - brightness) / _halves[index];

  /// The part of the modules of the two rings that have the correct color. It is approximately 0.5 if there is no code.
  double get ringShare {
    var correct = 0;
    final last = size - 1;
    for (var i = 1; i < last; i++) {
      for (final module in [i, last * size + i, i * size, i * size + last]) {
        if (colors[module] > 0) correct++;
      }
      for (final module in [size + i, (last - 1) * size + i, i * size + 1, i * size + last - 1]) {
        if (colors[module] < 0) correct++;
      }
    }
    return correct / (8 * (size - 2));
  }

  /// `true` for each module in a square of 4x4 modules or more with one color.
  ///
  /// The scrambler makes such a square with a probability of 1 to 32768. Thus it is a stain, a hole or a reflection.
  late final List<bool> isBlank = _blankModules();

  List<bool> _blankModules() {
    final blank = List.filled(size * size, false);
    for (var y = _ringWidth; y + _blankSide <= size - _ringWidth; y++) {
      for (var x = _ringWidth; x + _blankSide <= size - _ringWidth; x++) {
        if (!_hasOneColor(x, y)) continue;
        for (var row = y; row < y + _blankSide; row++) {
          blank.fillRange(row * size + x, row * size + x + _blankSide, true);
        }
      }
    }
    return blank;
  }

  bool _hasOneColor(int x, int y) {
    final isDark = colors[y * size + x] > 0;
    for (var row = y; row < y + _blankSide; row++) {
      for (var column = x; column < x + _blankSide; column++) {
        if (colors[row * size + column] > 0 != isDark) return false;
      }
    }
    return true;
  }
}

const _ringWidth = 2;
const _blankSide = 4;

/// Returns the average of the dark modules and the average of the light modules in the window around a module.
({double dark, double light}) _levelsAround(Float32List values, {required int size, required int x, required int y}) {
  final all = _sumAround(values, size: size, x: x, y: y, limit: double.infinity);
  final average = all.sum / all.count;
  final dark = _sumAround(values, size: size, x: x, y: y, limit: average);
  if (dark.count == 0) return (dark: average, light: average);
  return (dark: dark.sum / dark.count, light: (all.sum - dark.sum) / (all.count - dark.count));
}

/// Returns the sum and the number of the values below [limit] in the window around a module.
({double sum, int count}) _sumAround(
  Float32List values, {
  required int size,
  required int x,
  required int y,
  required double limit,
}) {
  var (sum, count) = (0.0, 0);
  for (var row = math.max(0, y - _radius); row <= math.min(size - 1, y + _radius); row++) {
    for (var column = math.max(0, x - _radius); column <= math.min(size - 1, x + _radius); column++) {
      final value = values[row * size + column];
      if (value >= limit) continue;
      sum += value;
      count++;
    }
  }
  return (sum: sum, count: count);
}
