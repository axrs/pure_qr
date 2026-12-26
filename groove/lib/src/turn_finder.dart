import 'dart:math';
import 'dart:typed_data';

import 'algebra.dart';
import 'gray_image.dart';
import 'groove_size.dart';

/// A possible size of the line and the angle where the line starts.
typedef Turn = ({GrooveSize size, double angle, double score});

/// Compares the outer turns of the line with the pilots of each size. The most probable size is the first.
List<Turn> findTurns(GrayImage image, List<double> pose) =>
    [for (final size in GrooveSize.values) _Band(image, pose, size).best()]..sort((a, b) => b.score.compareTo(a.score));

/// The outer turns of the disc as a straight band of samples.
final class _Band {
  _Band(this._image, this._pose, this._size) {
    _readSamples();
    _placePilots();
  }

  final GrayImage _image;
  final List<double> _pose;
  final GrooveSize _size;

  /// Paper that is not flat moves each sector a little, so each sector finds its own distance.
  static const _sectors = 12;
  static const _reach = 4;
  static const _turns = 12;

  late final int _columns = (4 * pi * dataOuter / _size.arc).round();
  late final int _rows = 2 * (_turns + 2) + 2 * _reach;
  late final Float32List _samples = Float32List(_rows * _columns);
  final _pilotRow = <int>[];
  final _pilotColumn = <int>[];
  final _pilotValue = <double>[];

  void _readSamples() {
    var sum = 0.0;
    for (var row = 0; row < _rows; row++) {
      final radius = dataOuter - (row - _reach) * _size.pitch / 2;
      for (var column = 0; column < _columns; column++) {
        final angle = 2 * pi * column / _columns;
        final (x, y) = project(_pose, radius * cos(angle), radius * sin(angle));
        sum += _samples[row * _columns + column] = _image.at(x, y);
      }
    }
    final mean = sum / _samples.length;
    for (var i = 0; i < _samples.length; i++) {
      _samples[i] -= mean;
    }
  }

  void _placePilots() {
    final layout = _size.layout;
    for (final cell in layout.pilots) {
      if (layout.turnOf[cell] >= _turns) break;
      final (radius, angle) = layout.positionOf(cell);
      _pilotRow.add(((dataOuter - radius) / _size.pitch * 2).round() + _reach);
      _pilotColumn.add((angle / (2 * pi) * _columns).round());
      _pilotValue.add(0.5 - layout.pilotLevels[cell] / (_size.levels - 1));
    }
  }

  Turn best() {
    var best = -1.0;
    var bestShift = 0;
    var sum = 0.0;
    var squares = 0.0;
    for (var shift = 0; shift < _columns; shift++) {
      final score = _scoreOf(shift);
      sum += score;
      squares += score * score;
      if (score > best) {
        best = score;
        bestShift = shift;
      }
    }
    final mean = sum / _columns;
    final spread = sqrt(squares / _columns - mean * mean);
    return (size: _size, angle: 2 * pi * bestShift / _columns, score: spread == 0 ? 0 : (best - mean) / spread);
  }

  double _scoreOf(int shift) {
    final sums = Float64List(_sectors * (2 * _reach + 1));
    for (var i = 0; i < _pilotRow.length; i++) {
      final sector = _pilotColumn[i] * _sectors ~/ (_columns + 1) * (2 * _reach + 1);
      var column = _pilotColumn[i] + shift;
      while (column >= _columns) {
        column -= _columns;
      }
      var at = (_pilotRow[i] - _reach) * _columns + column;
      for (var offset = 0; offset <= 2 * _reach; offset++) {
        sums[sector + offset] += _pilotValue[i] * _samples[at];
        at += _columns;
      }
    }
    var score = 0.0;
    for (var sector = 0; sector < _sectors; sector++) {
      var best = 0.0;
      for (var offset = 0; offset <= 2 * _reach; offset++) {
        best = max(best, sums[sector * (2 * _reach + 1) + offset]);
      }
      score += best;
    }
    return score;
  }
}
