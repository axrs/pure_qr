import 'dart:math' as math;

import 'package:pure_codes/src/core/linear_equations.dart';

/// A measured value `y` at the position `x`.
typedef Sample = ({double x, double y});

/// The coefficients of a polynomial. The constant is first.
typedef Curve = List<double>;

/// The number of times that [fitCurve] calculates the weights of the samples again.
const _rounds = 6;

/// Returns the value of [curve] at [x].
///
/// The decoder calls this for each position in a bent code, so it is a loop with no function.
double valueOf(Curve curve, double x) {
  var value = 0.0;
  for (var i = curve.length - 1; i >= 0; i--) {
    value = value * x + curve[i];
  }
  return value;
}

/// Returns the polynomial of [degree] 1 to 3 that is nearest to most of the [samples].
///
/// A sample that is far from the polynomial gets a small weight. Thus damage of up to 40% of a side has little effect.
/// Returns `null` if there are not sufficient samples.
Curve? fitCurve(List<Sample> samples, {required int degree}) {
  if (samples.length < 2 * degree + 4) return null;
  Curve? curve = _medianLine(samples);
  for (var round = 0; round < _rounds && curve != null; round++) {
    final current = curve;
    final errors = [for (final sample in samples) (sample.y - valueOf(current, sample.x)).abs()];
    final scale = math.max(0.15, 3 * _medianOf(errors));
    final weights = [for (final error in errors) _weightOf(error / scale)];
    final equations = LinearEquations(degree + 1);
    for (final (i, (:x, :y)) in samples.indexed) {
      equations.add([1, x, if (degree > 1) x * x, if (degree > 2) x * x * x], y, weights[i]);
    }
    curve = equations.solve();
  }
  return curve;
}

/// Returns the median of the distances between [curve] and the [samples].
double medianErrorOf(Curve curve, List<Sample> samples) =>
    _medianOf([for (final sample in samples) (sample.y - valueOf(curve, sample.x)).abs()]);

double _weightOf(double error) {
  final divisor = 1 + error * error;
  return 1 / (divisor * divisor);
}

double _medianOf(List<double> values) => ([...values]..sort())[values.length ~/ 2];

/// Returns the line with the median of all the slopes. Outliers have almost no effect on it.
Curve _medianLine(List<Sample> samples) {
  final slope = _medianOf([
    for (final (i, a) in samples.indexed)
      for (var j = i + 1; j < samples.length; j += 3) (samples[j].y - a.y) / (samples[j].x - a.x),
  ]);
  return [
    _medianOf([for (final sample in samples) sample.y - slope * sample.x]),
    slope,
  ];
}
