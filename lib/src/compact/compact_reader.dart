import 'dart:math' as math;

import 'package:pure_qr/src/compact/compact_format.dart';
import 'package:pure_qr/src/compact/compact_layout.dart';
import 'package:pure_qr/src/compact/compact_result.dart';
import 'package:pure_qr/src/compact/compact_text.dart';
import 'package:pure_qr/src/compact/compact_version.dart';
import 'package:pure_qr/src/compact/gray_view.dart';
import 'package:pure_qr/src/compact/map_refiner.dart';
import 'package:pure_qr/src/compact/module_map.dart';

/// The largest number of wrong bits in the format information.
const _maxWrongBits = 2;

/// The number of columns with which the reader starts.
const _firstColumns = 11;

/// The smallest number of correct modules in the first 6 modules of the timing patterns.
const _minTiming = 4;

/// The number of columns that the reader adds to the grid in one step.
const _columnStep = 4;

/// The number of columns before the end of the grid from which the reader calculates the position of the next columns.
///
/// With a small number, the reader can follow a code on paper that is not flat.
const _window = 24;

/// The smallest part of the modules with a fixed color that must be correct.
const _minFixed = 0.8;

/// The distance around a module in which the reader looks for dark and light modules.
const _neighbors = 3;

/// Reads the code with the finder pattern on [map]. Returns `null` if there is no code of the [formats].
CompactQrResult? readCompact(ModuleMap map, GrayView gray, Set<CompactQrFormat> formats) {
  final middle = _middleOf(map, gray);
  for (final format in formats) {
    final bits = firstFormatOf(format).fold(
      0,
      (bits, module) => bits << 1 | (map.averageAt(gray, module.x, module.y) < middle ? 1 : 0),
    );
    final (:info, :wrongBits) = nearestInfo(format, bits);
    // M1 cannot repair an error, so do not accept one here.
    if (wrongBits > (info.ecc == null ? 0 : _maxWrongBits)) continue;
    if (!_hasTiming(map, gray, info.version, middle: middle)) continue;
    if (_readInfo(map, gray, info) case final result?) return result;
  }
  return null;
}

/// Returns `true` if the first modules of the timing patterns have alternate colors.
///
/// This check is fast. In a photo with many QR codes, it rejects most of their finder patterns.
bool _hasTiming(ModuleMap map, GrayView gray, CompactVersion version, {required double middle}) {
  final isMicro = version.format == .micro;
  final correct = [
    for (var i = kFinderSide + 1; i < _firstColumns; i++)
      for (final (x, y) in [(i, 0), isMicro ? (0, i) : (i, version.height - 1)])
        if ((map.averageAt(gray, x, y) < middle) == i.isEven) i,
  ];
  return correct.length >= _minTiming;
}

/// Returns the brightness between the dark and the light modules of the finder pattern.
double _middleOf(ModuleMap map, GrayView gray) {
  final dark = [for (var i = 0; i < 7; i++) map.averageAt(gray, i, 0) + map.averageAt(gray, i, 6)];
  final light = [for (var i = 1; i < 6; i++) map.averageAt(gray, i, 1) + map.averageAt(gray, i, 5)];
  return dark.reduce((a, b) => a + b) / dark.length / 4 + light.reduce((a, b) => a + b) / light.length / 4;
}

CompactQrResult? _readInfo(ModuleMap map, GrayView gray, CompactInfo info) {
  final CompactInfo(:version, :ecc) = info;
  final CompactVersion(:width, :height, :format, :name) = version;
  final values = _Values(width, height);
  final last = _grow(map, gray, values);
  final layout = CompactLayout.of(version);
  if (values.shareOf(layout) < _minFixed) return null;
  final text = readCompactText(info, values.isDark);
  if (text == null) return null;
  final (w, h) = (width.toDouble(), height.toDouble());
  return CompactQrResult(
    text: text,
    format: format,
    name: name,
    width: width,
    height: height,
    ecc: ecc,
    corners: [map.pointAt(0, 0), last.pointAt(w, 0), last.pointAt(w, h), map.pointAt(0, h)],
  );
}

/// Reads the brightness of the modules, from the finder pattern to the right. Returns the map of the last columns.
///
/// After each step, the edges between the modules give a better map.
ModuleMap _grow(ModuleMap start, GrayView gray, _Values values) {
  final _Values(:width, :height) = values;
  var map = start;
  for (var from = 0, end = _firstColumns; from < width; from = end, end = math.min(width, end + _columnStep)) {
    final first = math.max(0, end - _window);
    map = refineMap(_limited(map, first, end, height: height), gray, _pairsIn(first, end, height: height));
    values.read(map, gray, from: from, to: end);
  }
  return map;
}

/// Returns the same map with its four points at the corners of the columns from [from] to [to].
ModuleMap _limited(ModuleMap map, int from, int to, {required int height}) {
  final modules = [
    for (final (x, y) in [(from, 0), (to, 0), (to, height), (from, height)]) (x: x.toDouble(), y: y.toDouble()),
  ];
  return ModuleMap(corners: [for (final (:x, :y) in modules) map.pointAt(x, y)], modules: modules);
}

List<ModulePair> _pairsIn(int from, int to, {required int height}) => [
  for (var y = 0; y < height; y++)
    for (var x = from; x < to; x++) ...[
      if (x + 1 < to) (x: x + 0.5, y: y + 0.5, dx: 1, dy: 0),
      if (y + 1 < height) (x: x + 0.5, y: y + 0.5, dx: 0, dy: 1),
    ],
];

/// The brightness of the modules of a code.
final class _Values {
  _Values(this.width, this.height) : _values = List.filled(width * height, 0);

  final int width;
  final int height;
  final List<double> _values;

  /// Reads the columns from [from] to the column before [to].
  void read(ModuleMap map, GrayView gray, {required int from, required int to}) {
    for (var y = 0; y < height; y++) {
      for (var x = from; x < to; x++) {
        _values[y * width + x] = map.averageAt(gray, x, y);
      }
    }
  }

  /// Compares a module with the modules near it. The light can be different in the parts of the code.
  bool isDark(CompactModule module) {
    var (min, max) = (double.infinity, 0.0);
    for (var y = math.max(0, module.y - _neighbors); y <= math.min(height - 1, module.y + _neighbors); y++) {
      for (var x = math.max(0, module.x - _neighbors); x <= math.min(width - 1, module.x + _neighbors); x++) {
        final value = _values[y * width + x];
        min = math.min(min, value);
        max = math.max(max, value);
      }
    }
    return _values[module.y * width + module.x] < (min + max) / 2;
  }

  /// Returns the part of the modules with a fixed color, outside the finder pattern, that are correct.
  double shareOf(CompactLayout layout) {
    final checks = [
      for (var y = 0; y < height; y++)
        for (var x = 0; x < width; x++)
          if (x > kFinderSide || y > kFinderSide)
            if (layout.colorAt(x, y) case final color?) isDark((x: x, y: y)) == color,
    ];
    return checks.where((isCorrect) => isCorrect).length / checks.length;
  }
}
