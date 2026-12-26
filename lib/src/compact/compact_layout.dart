import 'package:pure_qr/src/compact/compact_version.dart';

/// The columns of the alignment patterns of an rMQR code, for each width.
const Map<int, List<int>> _alignmentColumns = {
  43: [21],
  59: [19, 39],
  77: [25, 51],
  99: [23, 49, 75],
  139: [27, 55, 83, 111],
};

/// The side of the finder pattern in modules.
const kFinderSide = 7;

/// A module, with its column and its row.
typedef CompactModule = ({int x, int y});

/// The modules of one size of a compact code: those with a fixed color, and the order of the others.
final class CompactLayout {
  CompactLayout._(this.version) {
    version.format == .micro ? _addMicroPatterns() : _addRectangularPatterns();
    _addTiming();
  }

  /// Returns the layout of [version].
  factory CompactLayout.of(CompactVersion version) => _cache[version.name] ??= ._(version);

  static final Map<String, CompactLayout> _cache = {};

  /// The size of the code.
  final CompactVersion version;

  /// The color of each module with a fixed color. It is `true` for dark.
  final Map<CompactModule, bool> _fixed = {};

  /// The copies of the format information, from the first bit to the last bit.
  late final List<List<CompactModule>> formatCopies = version.format == .micro
      ? const [_microFormat]
      : [_firstFormat, _secondFormat];

  /// The modules of the words, in the order of the bits. The last ones can be without a bit.
  late final List<CompactModule> positions = _findPositions();

  /// Returns the fixed color of a module, or `null` if it has no fixed color.
  bool? colorAt(int x, int y) => _fixed[(x: x, y: y)];

  void _addMicroPatterns() => _addFinder();

  /// Adds the finder pattern and the light lines at its sides.
  void _addFinder() {
    for (var i = 0; i <= kFinderSide; i++) {
      for (var k = 0; k <= kFinderSide; k++) {
        if (k >= version.height) continue;
        final ring = [i, k, 6 - i, 6 - k].reduce((a, b) => a < b ? a : b);
        _fixed[(x: i, y: k)] = ring == 0 || ring >= 2;
      }
    }
  }

  void _addRectangularPatterns() {
    final CompactVersion(:width, :height) = version;
    _addFinder();
    for (var i = 0; i < 25; i++) {
      final (x, y) = (i % 5, i ~/ 5);
      _fixed[(x: width - 5 + x, y: height - 5 + y)] = x == 0 || x == 4 || y == 0 || y == 4 || i == 12;
    }
    for (final (x, y, isDark) in [
      ...[(0, height - 1, true), (1, height - 1, true), (2, height - 1, true)],
      if (height >= 11) ...[(0, height - 2, true), (1, height - 2, false)],
      ...[(width - 1, 0, true), (width - 2, 0, true), (width - 1, 1, true), (width - 2, 1, false)],
    ]) {
      _fixed[(x: x, y: y)] = isDark;
    }
    for (final column in _alignmentColumns[width] ?? const <int>[]) {
      for (var i = 0; i < 9; i++) {
        final (dx, dy) = (i % 3, i ~/ 3);
        _fixed[(x: column - 1 + dx, y: dy)] = _fixed[(x: column - 1 + dx, y: height - 1 - dy)] = i != 4;
      }
    }
  }

  /// Adds the lines with alternate colors, where there is no other pattern.
  void _addTiming() {
    final CompactVersion(:width, :height, :format) = version;
    final isMicro = format == .micro;
    for (var x = 0; x < width; x++) {
      for (final y in [0, if (!isMicro) height - 1]) {
        _fixed.putIfAbsent((x: x, y: y), () => x.isEven);
      }
    }
    for (var y = 0; y < height; y++) {
      for (final x in [
        0,
        if (!isMicro) ...[width - 1, ...?_alignmentColumns[width]],
      ]) {
        _fixed.putIfAbsent((x: x, y: y), () => y.isEven);
      }
    }
  }

  static const List<CompactModule> _microFormat = [
    (x: 1, y: 8), (x: 2, y: 8), (x: 3, y: 8), (x: 4, y: 8), (x: 5, y: 8), (x: 6, y: 8), (x: 7, y: 8), (x: 8, y: 8), //
    (x: 8, y: 7), (x: 8, y: 6), (x: 8, y: 5), (x: 8, y: 4), (x: 8, y: 3), (x: 8, y: 2), (x: 8, y: 1),
  ];

  static final List<CompactModule> _firstFormat = [
    for (var bit = 17; bit >= 0; bit--) (x: 8 + bit ~/ 5, y: 1 + bit % 5),
  ];

  List<CompactModule> get _secondFormat {
    final CompactVersion(:width, :height) = version;
    return [
      for (var bit = 17; bit >= 15; bit--) (x: width - 20 + bit, y: height - 6),
      for (var bit = 14; bit >= 0; bit--) (x: width - 8 + bit ~/ 5, y: height - 6 + bit % 5),
    ];
  }

  /// Goes through pairs of columns from the right to the left, first to the top, and then to the bottom.
  List<CompactModule> _findPositions() {
    final CompactVersion(:width, :height, :format) = version;
    final format_ = {for (final copy in formatCopies) ...copy};
    final right = format == .micro ? width - 1 : width - 2;
    return [
      for (var x = right, pair = 0; x > 0; x -= 2, pair++)
        for (var i = 0; i < height; i++)
          for (final column in [x, x - 1])
            if ((x: column, y: pair.isEven ? height - 1 - i : i) case final module)
              if (!_fixed.containsKey(module) && !format_.contains(module)) module,
    ];
  }
}

/// The columns and the rows near the finder pattern that have the first copy of the format information.
List<CompactModule> firstFormatOf(CompactQrFormat format) =>
    format == .micro ? CompactLayout._microFormat : CompactLayout._firstFormat;
