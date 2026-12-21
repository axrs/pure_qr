import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_qr/src/bitmap.dart';

/// The smallest size of a code with an alignment pattern.
const _firstAlignmentSize = 25;

/// The importance of one module. The timing patterns are important, because they give the number of modules.
const _finderWeight = 1;
const _quietWeight = 1;
const _alignmentWeight = 2;
const _timingWeight = 3;

/// A module whose color is the same in each code of one size.
typedef _Module = ({int x, int y, bool isDark, int weight});

/// The modules whose colors do not depend on the text of the code.
///
/// The element `n` of each list is for the module `n`: the position of its center, its color (1 is dark) and its
/// importance.
typedef KnownModules = ({Float64List x, Float64List y, Uint8List colors, Uint8List weights, int totalWeight});

/// The tables for each size that a decode used.
final Map<int, KnownModules> _cache = {};

/// Returns the known modules of a code of [size] modules, with one line of the quiet zone on each side.
///
/// Modules that are near each other in the code are not near each other in the list. Thus the first modules of the list
/// are sufficient to see that a position is wrong.
KnownModules knownModulesOf(int size) => _cache[size] ??= _tableOf(
  _mixed([
    ..._finderModules(size),
    ..._timingModules(size),
    ..._quietModules(size),
    if (size >= _firstAlignmentSize) ..._alignmentModules(size),
  ]),
);

/// The smallest part of the modules at the center of the finder patterns that must have the correct color in a code.
///
/// In the photos of `task benchmark:detection`, each code had 0.6 or more, and most trios that are not a code had less.
const kMinFinderCoreShare = 0.6;

/// Returns the part of the modules at the center of the three finder patterns of [code] with the correct color.
double finderCoreShare(Bitmap code) {
  final (:x, :y, :colors, weights: _, :totalWeight) = finderCoresOf(code.width);
  var correct = 0;
  for (var i = 0; i < x.length; i++) {
    if (code.get(x: x[i].toInt(), y: y[i].toInt()) == (colors[i] == 1)) correct++;
  }
  return correct / totalWeight;
}

/// Returns the 5 x 5 modules at the center of each of the three finder patterns of a code of [size] modules.
///
/// These modules are near the center of the pattern. Thus they agree with the grid also if the camera saw the code
/// from the side.
KnownModules finderCoresOf(int size) => _coreCache[size] ??= _tableOf(_finderModules(size, maxRing: 2).toList());

/// The tables of the centers of the finder patterns for each size that a decode used.
final Map<int, KnownModules> _coreCache = {};

/// Returns the three finder patterns with the light line around them.
///
/// The ring of a module is its distance from the center of the pattern. If [maxRing] is less than 4, the function
/// returns only the modules up to this ring.
Iterable<_Module> _finderModules(int size, {int maxRing = 4}) sync* {
  for (var y = 0; y < 8; y++) {
    for (var x = 0; x < 8; x++) {
      final ring = math.max((x - 3).abs(), (y - 3).abs());
      if (ring > maxRing) continue;
      final isDark = ring != 2 && ring != 4;
      yield (x: x, y: y, isDark: isDark, weight: _finderWeight);
      yield (x: size - 1 - x, y: y, isDark: isDark, weight: _finderWeight);
      yield (x: x, y: size - 1 - y, isDark: isDark, weight: _finderWeight);
    }
  }
}

Iterable<_Module> _timingModules(int size) sync* {
  for (var i = 8; i < size - 8; i++) {
    yield (x: i, y: 6, isDark: i.isEven, weight: _timingWeight);
    yield (x: 6, y: i, isDark: i.isEven, weight: _timingWeight);
  }
}

Iterable<_Module> _quietModules(int size) sync* {
  for (var i = 0; i < size; i++) {
    for (final side in [-1, size]) {
      yield (x: i, y: side, isDark: false, weight: _quietWeight);
      yield (x: side, y: i, isDark: false, weight: _quietWeight);
    }
  }
}

/// Returns the alignment pattern that is nearest to the bottom right corner.
Iterable<_Module> _alignmentModules(int size) sync* {
  for (var y = -2; y <= 2; y++) {
    for (var x = -2; x <= 2; x++) {
      final isDark = math.max(x.abs(), y.abs()) != 1;
      yield (x: size - 7 + x, y: size - 7 + y, isDark: isDark, weight: _alignmentWeight);
    }
  }
}

/// Returns [modules] in an order that has no pattern, but that is always the same.
List<_Module> _mixed(List<_Module> modules) => modules..shuffle(math.Random(1));

KnownModules _tableOf(List<_Module> modules) => (
  x: .fromList([for (final module in modules) module.x + 0.5]),
  y: .fromList([for (final module in modules) module.y + 0.5]),
  colors: .fromList([for (final module in modules) module.isDark ? 1 : 0]),
  weights: .fromList([for (final module in modules) module.weight]),
  totalWeight: modules.fold(0, (sum, module) => sum + module.weight),
);
