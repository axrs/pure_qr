import 'package:pure_codes/src/aztec/aztec_grid.dart';
import 'package:pure_codes/src/aztec/aztec_layout.dart';
import 'package:pure_codes/src/core/gray_view.dart';

/// The data of the center of a code: the `grid` in the correct orientation, the layout, and the number of data words.
typedef AztecCenter = ({AztecGrid grid, AztecLayout layout, int orientation, int dataWords});

/// The largest number of orientation modules with a wrong color. There are 12 of them.
const _maxWrongMarks = 2;

/// The smallest part of the clear modules that agree with the squares of the center.
const _minAgreement = 0.6;

/// The parts of the light of the neighbors that the reader removes, one after the other. An image is not always sharp.
const _strengths = [0.0, 0.5];

/// Reads the mode message around the center of the code at [grid]. Returns `null` if there is no code.
///
/// The message has its own error correction, so a wrong message is rare.
AztecCenter? readMode(AztecGrid grid, GrayView gray, {required bool isInverted}) {
  for (final strength in _strengths) {
    for (final center in _centers) {
      final colors = _Colors.of(grid, (gray: gray, strength: strength), center, isInverted: isInverted);
      if (colors == null) continue;
      if (_readTurned(grid, colors, center) case final found?) return found;
    }
  }
  return null;
}

/// Reads the message in each orientation in which the marks are correct, with the best first.
AztecCenter? _readTurned(AztecGrid grid, _Colors colors, AztecLayout center) {
  final orientations = [
    for (var i = 0; i < kAztecOrientations; i++) (wrong: colors.wrongMarks(grid.turned(i)), orientation: i),
  ].where((entry) => entry.wrong <= _maxWrongMarks).toList()..sort((a, b) => a.wrong.compareTo(b.wrong));
  for (final (wrong: _, :orientation) in orientations) {
    final turned = grid.turned(orientation);
    if (_decode(colors.modeBitsOf(turned), center) case (:final layout, :final dataWords)) {
      return (grid: turned, layout: layout, orientation: orientation, dataWords: dataWords);
    }
  }
  return null;
}

/// The image, and the part of the light of the neighbors to remove from each module.
typedef _View = ({GrayView gray, double strength});

double _read(_View view, AztecGrid grid, {required int column, required int row}) {
  final (:gray, :strength) = view;
  final (x, y) = (column.toDouble(), row.toDouble());
  final value = grid.brightnessAt(gray, x, y);
  if (strength == 0) return value;
  final around =
      grid.brightnessAt(gray, x - 1, y) +
      grid.brightnessAt(gray, x + 1, y) +
      grid.brightnessAt(gray, x, y - 1) +
      grid.brightnessAt(gray, x, y + 1);
  return value + strength * (value - around / 4);
}

/// A layout of each type. The center is the same for each number of layers.
final List<AztecLayout> _centers = [
  AztecLayout(isCompact: false, layers: 1),
  AztecLayout(isCompact: true, layers: 1),
];

({AztecLayout layout, int dataWords})? _decode(List<int> bits, AztecLayout center) {
  final AztecLayout(:isCompact, :modeBits) = center;
  final words = [for (var i = 0; i < bits.length; i += 4) bits.sublist(i, i + 4).fold(0, (sum, bit) => sum * 2 + bit)];
  final repaired = kModeField.repair(words, modeBits.parity ~/ 4);
  if (repaired == null) return null;
  final value = repaired.take(words.length - modeBits.parity ~/ 4).fold(0, (sum, word) => sum * 16 + word);
  final layout = AztecLayout(isCompact: isCompact, layers: (value >> modeBits.words) + 1);
  final dataWords = (value & ((1 << modeBits.words) - 1)) + 1;
  return dataWords < layout.wordCount ? (layout: layout, dataWords: dataWords) : null;
}

/// Compares the brightness of a module with the squares of the center.
final class _Colors {
  _Colors._(this._view, this._center, {required this._middle, required this._sign});

  /// Returns `null` if the squares of the [center] are not in the image.
  static _Colors? of(AztecGrid grid, _View view, AztecLayout center, {required bool isInverted}) {
    final sums = [0.0, 0.0];
    final values = <({double value, bool isDark})>[];
    final reach = center.modeDistance - 1;
    for (var y = -reach; y <= reach; y++) {
      for (var x = -reach; x <= reach; x++) {
        final isDark = center.patternAt(x, y)! != isInverted;
        final value = _read(view, grid, column: x, row: y);
        sums[isDark ? 1 : 0] += value;
        values.add((value: value, isDark: isDark));
      }
    }
    final darkCount = values.where((entry) => entry.isDark).length;
    final middle = (sums[0] / (values.length - darkCount) + sums[1] / darkCount) / 2;
    final correct = values.where((entry) => (entry.value < middle) == entry.isDark).length;
    if ((2 * correct - values.length) / values.length < _minAgreement) return null;
    return ._(view, center, middle: middle, sign: isInverted ? -1 : 1);
  }

  final _View _view;
  final AztecLayout _center;
  final double _middle;
  final int _sign;

  bool _isDark(AztecGrid grid, int x, int y) => _sign * (_middle - _read(_view, grid, column: x, row: y)) > 0;

  /// Returns the number of orientation modules that have the wrong color.
  int wrongMarks(AztecGrid grid) {
    final d = _center.modeDistance;
    return [
      for (final (x, y) in [(-d, -d), (d, -d), (d, d), (-d, d)]) ...[(x, y), (x - x.sign, y), (x, y - y.sign)],
    ].where((mark) => _isDark(grid, mark.$1, mark.$2) != _center.patternAt(mark.$1, mark.$2)).length;
  }

  List<int> modeBitsOf(AztecGrid grid) {
    final AztecLayout(:size, :mode) = _center;
    return [
      for (final position in mode) _isDark(grid, position % size - size ~/ 2, position ~/ size - size ~/ 2) ? 1 : 0,
    ];
  }
}
