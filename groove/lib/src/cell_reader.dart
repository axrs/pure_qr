import 'dart:math';
import 'dart:typed_data';

import 'algebra.dart';
import 'groove_size.dart';
import 'warp.dart';

/// How sure the reader is of each bit, and the average error in levels.
typedef Cells = ({Float32List beliefs, double error});

/// Measures the width of the line at each cell. Returns `null` if the photo is not clear enough.
Cells? readCells(Warp warp) {
  final equalizer = _Equalizer(warp)..learn();
  // Above this error the correction cannot find the message, so the slow search is a waste of time.
  if (equalizer.error > (warp.size.bits == 1 ? 0.42 : 0.6)) return null;
  return (beliefs: equalizer.beliefs(), error: equalizer.error);
}

/// Learns from the pilots of each area how the brightness around a cell gives its level.
///
/// This removes most of the blur and the effect of ink that spreads.
final class _Equalizer {
  _Equalizer(this._warp) : _layout = _warp.layout, _size = _warp.size;

  final Warp _warp;
  final GrooveLayout _layout;
  final GrooveSize _size;

  static const _columns = 6;
  static const _count = _columns * 2;
  static const _terms = Warp.sampleCount;

  final List<List<double>> _weights = [];
  final List<double> _variances = [];

  /// The average error of the pilots, in levels.
  double error = 0;

  int _areaOf(int cell) {
    final (radius, angle) = _layout.positionOf(cell);
    final column = min(_columns - 1, angle / (2 * pi) * _columns).floor();
    return 2 * column + (radius < (dataOuter + dataInner) / 2 ? 1 : 0);
  }

  void learn() {
    final samples = [for (final cell in _layout.pilots) _sampleOf(cell)];
    final areas = [for (final cell in _layout.pilots) _areaOf(cell)];
    final systems = [for (var i = 0; i < _count; i++) newSystem(_terms)];
    for (var i = 0; i < samples.length; i++) {
      addMeasurement(systems[areas[i]], samples[i], _layout.pilotLevels[_layout.pilots[i]].toDouble());
    }
    final total = _totalOf(systems);
    for (final system in systems) {
      _weights.add(solve(_mix(system, total, samples.length)));
    }
    _measure(samples, areas);
  }

  Float64List _sampleOf(int cell) {
    final sample = Float64List(_terms);
    _warp.sample(cell, sample);
    return sample;
  }

  List<Float64List> _totalOf(List<List<Float64List>> systems) {
    final total = newSystem(_terms);
    for (final system in systems) {
      for (var i = 0; i < _terms; i++) {
        for (var j = 0; j <= _terms; j++) {
          total[i][j] += system[i][j];
        }
      }
    }
    return total;
  }

  /// Adds a small part of the full disc to an area, so that an area with dirt keeps usable weights.
  List<Float64List> _mix(List<Float64List> system, List<Float64List> total, int pilots) {
    final mixed = newSystem(_terms);
    for (var i = 0; i < _terms; i++) {
      for (var j = 0; j <= _terms; j++) {
        mixed[i][j] = system[i][j] + 0.08 * total[i][j];
      }
      mixed[i][i] += 0.002 * pilots / _count;
    }
    return mixed;
  }

  void _measure(List<Float64List> samples, List<int> areas) {
    final squares = Float64List(_count);
    final counts = List.filled(_count, 0);
    for (var i = 0; i < samples.length; i++) {
      squares[areas[i]] += pow(_levelOf(samples[i], areas[i]) - _layout.pilotLevels[_layout.pilots[i]], 2);
      counts[areas[i]]++;
    }
    for (var i = 0; i < _count; i++) {
      _variances.add(max(1e-3, squares[i] / max(8, counts[i] - 0.7 * _terms)));
    }
    error = sqrt(squares.fold(0.0, (sum, value) => sum + value) / samples.length);
  }

  double _levelOf(Float64List sample, int area) {
    final weights = _weights[area];
    var level = 0.0;
    for (var i = 0; i < _terms; i++) {
      level += weights[i] * sample[i];
    }
    return level;
  }

  Float32List beliefs() {
    final beliefs = Float32List(_layout.codedBits);
    final sample = Float64List(_terms);
    for (var i = 0; i < _layout.data.length; i++) {
      final cell = _layout.data[i];
      _warp.sample(cell, sample);
      final area = _areaOf(cell);
      final level = _levelOf(sample, area);
      for (var bit = 0; bit < _size.bits; bit++) {
        beliefs[i * _size.bits + bit] = _beliefOf(level, bit, _variances[area]);
      }
    }
    return beliefs;
  }

  double _beliefOf(double level, int bit, double variance) {
    var zero = double.infinity;
    var one = double.infinity;
    for (var i = 0; i < _size.levels; i++) {
      final distance = (level - i) * (level - i);
      if (((i ^ (i >> 1)) >> (_size.bits - 1 - bit)) & 1 == 0) {
        zero = min(zero, distance);
      } else {
        one = min(one, distance);
      }
    }
    return ((one - zero) / (2 * variance)).clamp(-20.0, 20.0);
  }
}
