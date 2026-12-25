import 'package:pure_codes/src/aruco/aruco_format.dart';
import 'package:pure_codes/src/core/gray_view.dart';
import 'package:pure_codes/src/core/ring_frame.dart';

/// A marker in a frame. The corner `turns` of the frame is the top left corner of the marker.
typedef MarkerMatch = ({ArucoFormat format, int id, int turns, int repairs});

/// The smallest side of a cell, in pixels.
const _minCellSide = 1.5;

/// The smallest difference between the brightness of the border and of the paper around it.
const _minContrast = 12;

/// The largest part of the paper around the border that can be dark. In a QR code, there are dark modules around a shape.
const _maxDarkPaper = 0.15;

/// The largest part of the positions in the cells with a different color than their cell.
///
/// A shape that is not a marker has edges in the middle of the cells.
const _maxMixed = 0.06;

/// The distance from the center of a cell to the other positions that the reader reads, in cells.
const _spread = 0.25;

/// The positions in a cell that the reader reads, from the center of the cell.
const _positions = [(0.0, 0.0), (_spread, 0.0), (-_spread, 0.0), (0.0, _spread), (0.0, -_spread)];

/// Returns the marker of one of the [formats] whose dark border has its outer edge at [frame].
///
/// Returns `null` if there is no marker. If the frame agrees with two kinds, the one with fewer repairs is the result.
MarkerMatch? readMarker(RingFrame frame, GrayView gray, {required Iterable<ArucoFormat> formats}) {
  final matches = [
    for (final format in formats)
      if (frame.shortSide >= _minCellSide * (format.cells + 2)) ?_CellReader(frame, gray, format).match(),
  ]..sort((a, b) => a.repairs.compareTo(b.repairs));
  return matches.firstOrNull;
}

final class _CellReader {
  _CellReader(this._frame, this._gray, this._format);

  final RingFrame _frame;
  final GrayView _gray;
  final ArucoFormat _format;

  /// The number of cells on a side, with the border.
  late final int _side = _format.cells + 2;

  /// The brightness at each position of a cell. The cell (0, 0) is the corner of the border.
  List<double> _samplesAt(int x, int y) => [
    for (final (dx, dy) in _positions)
      if (_frame.pointAt((x: (x + 0.5 + dx) / _side, y: (y + 0.5 + dy) / _side)) case final point)
        _gray.at(point.x, point.y),
  ];

  double _brightnessAt(int x, int y) => _averageOf(_samplesAt(x, y));

  /// The brightness of the cells of a square around the marker. The [depth] is -1 outside the border, and 0 on it.
  List<double> _squareAt(int depth) => [
    for (var i = 0; i < _side; i++) ...[
      _brightnessAt(i, depth),
      _brightnessAt(_side - 1 - depth, i),
      _brightnessAt(i, _side - 1 - depth),
      _brightnessAt(depth, i),
    ],
  ];

  MarkerMatch? match() {
    final (border, paper) = (_squareAt(0), _squareAt(-1));
    final (dark, light) = (_averageOf(border), _averageOf(paper));
    if (light - dark < _minContrast) return null;
    final middle = (dark + light) / 2;
    bool isLight(double value) => value > middle;
    // A letter or a group of modules of a QR code can look like a marker with a hole in its border.
    if (border.where(isLight).length > _format.maxRepairs) return null;
    if (paper.where(isLight).length < (1 - _maxDarkPaper) * paper.length) return null;
    final samples = [
      for (var y = 1; y <= _format.cells; y++)
        for (var x = 1; x <= _format.cells; x++) _samplesAt(x, y),
    ];
    final cells = [for (final cell in samples) _averageOf(cell) < middle];
    final mixed = [
      for (final (i, cell) in samples.indexed) cell.where((value) => value < middle != cells[i]).length,
    ].reduce((a, b) => a + b);
    if (mixed > _maxMixed * _positions.length * cells.length) return null;
    return _matchCells(cells, _format);
  }
}

double _averageOf(List<double> values) => values.reduce((a, b) => a + b) / values.length;

/// The markers of each kind, in the order of their numbers.
final Map<ArucoFormat, List<List<bool>>> _markers = {
  for (final format in ArucoFormat.values)
    format: [for (var id = 0; id < ArucoFormat.markerCount; id++) format.markerOf(id)],
};

/// Compares the [cells] with each marker, in each of its 4 directions.
MarkerMatch? _matchCells(List<bool> cells, ArucoFormat format) {
  var turned = cells;
  MarkerMatch? best;
  for (var turns = 0; turns < 4; turns++) {
    for (final (id, marker) in _markers[format]!.indexed) {
      final repairs = _differencesOf(turned, marker);
      if (repairs <= format.maxRepairs && (best == null || repairs < best.repairs)) {
        best = (format: format, id: id, turns: turns, repairs: repairs);
      }
    }
    turned = _turn(turned, format.cells);
  }
  return best;
}

int _differencesOf(List<bool> a, List<bool> b) {
  var count = 0;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) count++;
  }
  return count;
}

/// Turns the cells. The cell at the top right goes to the top left.
List<bool> _turn(List<bool> cells, int side) => [
  for (var y = 0; y < side; y++)
    for (var x = 0; x < side; x++) cells[x * side + side - 1 - y],
];
