import 'dart:math';
import 'dart:typed_data';

import 'algebra.dart';
import 'gray_image.dart';
import 'groove_size.dart';
import 'hub_finder.dart';

/// A point of the photo that lies on a circle of the disc.
typedef _Edge = ({double x, double y, double radius});

/// Finds the camera matrix from the disc to the [image], with the rim and the dot of the disc.
///
/// The circles do not show the turn of the disc, so the angle 0 of the result is not the start of the line. Returns
/// `null` if the dot is not in the center of a disc.
List<double>? findPose(GrayImage image, Hub hub) => _PoseFitter(image, hub)._find();

final class _PoseFitter {
  _PoseFitter(this._image, this._hub);

  final GrayImage _image;
  final Hub _hub;
  final List<_Edge> _edges = [];

  List<double>? _find() {
    final radii = _findDot();
    if (radii == null) return null;
    _findRim(radii);
    final distances = [
      for (final edge in _edges)
        if (edge.radius == 1) sqrt(pow(edge.x - _hub.x, 2) + pow(edge.y - _hub.y, 2)),
    ]..sort();
    if (distances.length < 160) return null;
    final radius = distances[distances.length ~/ 2];
    return _fit([radius, 0, _hub.x, 0, radius, _hub.y, 0, 0]);
  }

  /// Gives the brightness at a distance from the dot, as the average of a short arc.
  double _at(double angle, double distance, double arc) {
    var sum = 0.0;
    for (var i = -2; i <= 2; i++) {
      final a = angle + i * arc / 2 / distance;
      sum += _image.at(_hub.x + distance * cos(a), _hub.y + distance * sin(a));
    }
    return sum / 5;
  }

  /// Finds the edge of the dot. Gives its radius in each direction.
  List<double>? _findDot() {
    final dark = _at(0, 0.3 * _hub.radius, 1);
    final radii = <double>[];
    for (var i = 0; i < 360; i++) {
      final angle = i * pi / 180;
      final light = _at(angle, 1.6 * _hub.radius, 2);
      if (light < dark + 25) return null;
      var distance = 0.3 * _hub.radius;
      while (distance < 1.6 * _hub.radius && _at(angle, distance, 2) < (dark + light) / 2) {
        distance += 0.25;
      }
      radii.add(distance);
      _add(angle, distance, hubRadius);
    }
    return radii;
  }

  void _add(double angle, double distance, double radius) =>
      _edges.add((x: _hub.x + distance * cos(angle), y: _hub.y + distance * sin(angle), radius: radius));

  /// Finds the outer edge of the rim: the outermost step to light, near the distance that the dot predicts.
  void _findRim(List<double> radii) {
    for (var i = 0; i < 360; i++) {
      final angle = i * pi / 180;
      final near = [for (var k = -8; k <= 8; k++) radii[(i + k) % 360]]..sort();
      final distance = _rimAt(angle, near[8] / hubRadius);
      if (distance != null) _add(angle, distance, 1);
    }
  }

  double? _rimAt(double angle, double expected) {
    double stepAt(double distance) => _at(angle, distance + 1.5, 6) - _at(angle, distance - 1.5, 6);
    final contrast = _at(angle, 0.2 * expected, 6) - _at(angle, 0.05 * expected, 2);
    for (var distance = 1.35 * expected; distance > 0.72 * expected; distance -= 0.5) {
      final x = _hub.x + (distance + 4) * cos(angle);
      final y = _hub.y + (distance + 4) * sin(angle);
      if (x < 2 || y < 2 || x > _image.width - 2 || y > _image.height - 2) continue;
      final step = stepAt(distance);
      if (step < 0.3 * contrast || step < stepAt(distance - 0.5) || step < stepAt(distance + 0.5)) continue;
      return distance + peakOf(stepAt(distance - 1), step, stepAt(distance + 1));
    }
    return null;
  }

  /// The distance of an edge from its circle, in pixels.
  double _errorOf(List<double> inverse, double scale, _Edge edge) {
    final (x, y) = project(inverse, edge.x, edge.y);
    return (sqrt(x * x + y * y) - edge.radius) * scale;
  }

  List<double> _errorsOf(List<double> pose, double scale) {
    final inverse = inverseOf([...pose, 1]);
    return [for (final edge in _edges) _errorOf(inverse, scale, edge)];
  }

  /// Moves the camera in small steps. An edge with a large error, for example from dirt, has little effect.
  List<double>? _fit(List<double> start) {
    final scale = start[0];
    var pose = start;
    for (final limit in [scale / 40, scale / 160, 1.5]) {
      pose = _improve(pose, scale, max(1.5, limit));
    }
    final errors = _errorsOf(pose, scale);
    final good = errors.where((error) => error.abs() < max(3, scale / 80)).length;
    return good < 0.6 * errors.length ? null : [...pose, 1];
  }

  List<double> _improve(List<double> start, double scale, double limit) {
    double costOf(List<double> errors) {
      final cost = errors.fold(0.0, (sum, error) => sum + log(1 + error * error / (limit * limit)));
      return cost.isFinite ? cost : double.maxFinite;
    }

    var pose = start;
    var cost = costOf(_errorsOf(pose, scale));
    var damping = 1e-2;
    for (var round = 0; round < 25 && damping < 1e5; round++) {
      final system = _systemOf(pose, scale, limit);
      for (var i = 0; i < 8; i++) {
        system[i][i] = system[i][i] * (1 + damping) + (i < 6 ? 1e-3 : 1e-1);
      }
      final step = solve(system);
      final next = [for (var i = 0; i < 8; i++) pose[i] + step[i]];
      final nextCost = costOf(_errorsOf(next, scale));
      if (nextCost >= cost) {
        damping *= 6;
        continue;
      }
      final isDone = cost - nextCost < 1e-6 * cost;
      pose = next;
      cost = nextCost;
      damping = max(1e-7, damping / 5);
      if (isDone) break;
    }
    return pose;
  }

  List<Float64List> _systemOf(List<double> pose, double scale, double limit) {
    final errors = _errorsOf(pose, scale);
    const steps = [1e-2, 1e-2, 1e-2, 1e-2, 1e-2, 1e-2, 1e-6, 1e-6];
    final moved = [
      for (var i = 0; i < 8; i++) _errorsOf([...pose]..[i] += steps[i], scale),
    ];
    final system = newSystem(8);
    for (var i = 0; i < errors.length; i++) {
      final factors = [for (var k = 0; k < 8; k++) (moved[k][i] - errors[i]) / steps[k]];
      addMeasurement(system, factors, -errors[i], 1 / (1 + pow(errors[i] / limit, 2)));
    }
    return system;
  }
}
