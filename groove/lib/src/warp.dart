import 'dart:math';
import 'dart:typed_data';

import 'algebra.dart';
import 'gray_image.dart';
import 'groove_size.dart';

/// The position of each cell in the photo, also if the lens or the paper bends the disc.
final class Warp {
  /// Starts with a flat disc. The method [fit] finds how it bends.
  Warp(this._image, this._pose, this._angle, this.size) : layout = size.layout {
    _placePilots();
  }

  final GrayImage _image;
  final List<double> _pose;
  final double _angle;

  /// The size of the line.
  final GrooveSize size;

  /// The cells of the line.
  final GrooveLayout layout;

  static const _columns = 16;
  static const _rows = 4;
  static const _terms = 12;

  /// The bend away from the center and the bend along the line, as sums of the shapes of [_shapesAt].
  List<double> _out = List.filled(_terms, 0);
  List<double> _along = List.filled(_terms, 0);

  late final Float64List _radius = Float64List(layout.pilots.length);
  late final Float64List _turn = Float64List(layout.pilots.length);
  late final Float64List _value = Float64List(layout.pilots.length);
  final List<List<int>> _areas = [for (var i = 0; i < _columns * _rows; i++) []];

  void _placePilots() {
    for (var i = 0; i < layout.pilots.length; i++) {
      final (radius, angle) = layout.positionOf(layout.pilots[i]);
      _radius[i] = radius;
      _turn[i] = angle;
      _value[i] = 0.5 - layout.pilotLevels[layout.pilots[i]] / (size.levels - 1);
      final column = min(_columns - 1, angle / (2 * pi) * _columns).floor();
      final row = ((dataOuter - radius) / (dataOuter - dataInner) * _rows).floor().clamp(0, _rows - 1);
      _areas[column * _rows + row].add(i);
    }
  }

  double _brightnessAt(double radius, double angle) {
    final (x, y) = project(_pose, radius * cos(angle), radius * sin(angle));
    return _image.at(x, y);
  }

  List<double> _shapesAt(double radius, double angle) {
    final x = radius * cos(angle);
    final y = radius * sin(angle);
    final a = x * x - y * y;
    final b = 2 * x * y;
    final s = x * x + y * y;
    return [1, x, y, s, a, b, s * x, s * y, x * a - y * b, x * b + y * a, s * a, s * b];
  }

  double _sum(List<double> factors, List<double> shapes) {
    var sum = 0.0;
    for (var i = 0; i < _terms; i++) {
      sum += factors[i] * shapes[i];
    }
    return sum;
  }

  /// Measures how far each area moved, and puts a smooth bend through these measurements.
  void fit() {
    for (final (reach, step) in const [(5, 0.5), (4, 0.4), (3, 0.25), (3, 0.25)]) {
      final out = newSystem(_terms);
      final along = newSystem(_terms);
      for (final area in _areas) {
        final move = _moveOf(area, reach, step);
        if (move == null) continue;
        addMeasurement(out, move.shapes, move.out, move.weight);
        addMeasurement(along, move.shapes, move.along, move.weight);
      }
      for (var i = 0; i < _terms; i++) {
        out[i][i] += 1e-3;
        along[i][i] += 1e-3;
      }
      final moreOut = solve(out);
      final moreAlong = solve(along);
      _out = [for (var i = 0; i < _terms; i++) _out[i] + moreOut[i]];
      _along = [for (var i = 0; i < _terms; i++) _along[i] + moreAlong[i]];
    }
  }

  ({List<double> shapes, double out, double along, double weight})? _moveOf(List<int> area, int reach, double step) {
    if (area.length < 20) return null;
    final side = 2 * reach + 1;
    final bends = [
      for (final i in area)
        () {
          final shapes = _shapesAt(_radius[i], _turn[i]);
          return (_sum(_out, shapes), _sum(_along, shapes));
        }(),
    ];
    final scores = Float64List(side * side);
    var best = reach * side + reach;
    for (var i = 0; i < scores.length; i++) {
      final out = (i ~/ side - reach) * step * size.pitch;
      final along = (i % side - reach) * step * size.arc;
      scores[i] = _scoreOf(area, bends, out, along);
      if (scores[i] > scores[best]) best = i;
    }
    final row = best ~/ side;
    final column = best % side;
    final isOnBorder = row == 0 || column == 0 || row == side - 1 || column == side - 1;
    if (isOnBorder || scores[best] < 0.12) return null;
    final radius = area.fold(0.0, (sum, i) => sum + _radius[i]) / area.length;
    final angle = area.fold(0.0, (sum, i) => sum + _turn[i]) / area.length;
    return (
      shapes: _shapesAt(radius, angle),
      out: (row - reach + peakOf(scores[best - side], scores[best], scores[best + side])) * step * size.pitch,
      along: (column - reach + peakOf(scores[best - 1], scores[best], scores[best + 1])) * step * size.arc,
      weight: scores[best] * scores[best],
    );
  }

  /// Gives the correlation between the brightness and the pilots of an area, from -1 to 1.
  double _scoreOf(List<int> area, List<(double, double)> bends, double out, double along) {
    var product = 0.0, sum = 0.0, squares = 0.0, values = 0.0, valueSquares = 0.0;
    for (var k = 0; k < area.length; k++) {
      final i = area[k];
      final radius = _radius[i] + bends[k].$1 + out;
      final brightness = _brightnessAt(radius, _turn[i] + _angle + (bends[k].$2 + along) / _radius[i]);
      product += brightness * _value[i];
      sum += brightness;
      squares += brightness * brightness;
      values += _value[i];
      valueSquares += _value[i] * _value[i];
    }
    final count = area.length;
    final spread = (squares - sum * sum / count) * (valueSquares - values * values / count);
    return spread <= 0 ? 0 : (product - sum * values / count) / sqrt(spread);
  }

  /// The number of values that [sample] gives.
  static const sampleCount = 36;

  /// Reads the brightness of 7 x 5 points around the center of a [cell]. The last value is always 1.
  void sample(int cell, Float64List into) {
    final (radius, turn) = layout.positionOf(cell);
    final shapes = _shapesAt(radius, turn);
    final centerRadius = radius + _sum(_out, shapes);
    final centerAngle = turn + _angle + _sum(_along, shapes) / radius;
    var at = 0;
    for (var i = -3; i <= 3; i++) {
      final angle = centerAngle + i * 0.5 * size.arc / radius;
      final c = cos(angle);
      final s = sin(angle);
      for (var j = -2; j <= 2; j++) {
        final r = centerRadius + j * 0.5 * size.pitch;
        final (x, y) = project(_pose, r * c, r * s);
        into[at++] = (_image.at(x, y) - 120) / 100;
      }
    }
    into[at] = 1;
  }
}
