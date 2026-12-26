import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_codes/src/core/linear_equations.dart';
import 'package:pure_codes/src/core/median.dart';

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
///
/// The [start] is the result of [medianLineOf] for the samples, if the caller has it.
Curve? fitCurve(List<Sample> samples, {required int degree, Curve? start}) {
  if (samples.length < 2 * degree + 4) return null;
  Curve? curve = start ?? medianLineOf(samples);
  for (var round = 0; round < _rounds && curve != null; round++) {
    final next = _improve(curve, samples, degree: degree);
    if (next != null && _isSame(curve, next)) return next;
    curve = next;
  }
  return curve;
}

/// The change of a curve that has no effect, in pixels.
const _smallChange = 1e-4;

bool _isSame(Curve a, Curve b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if ((a[i] - b[i]).abs() > _smallChange) return false;
  }
  return true;
}

/// Returns the curve for the samples with the weights that their distances from [curve] give.
Curve? _improve(Curve curve, List<Sample> samples, {required int degree}) {
  final errors = _errorsOf(curve, samples);
  final scale = math.max(0.15, 3 * medianOf(.fromList(errors)));
  // The sums of the powers of the positions, and of the powers multiplied by the values.
  final powers = Float64List(2 * degree + 1);
  final products = Float64List(degree + 1);
  for (var i = 0; i < errors.length; i++) {
    final (:x, :y) = samples[i];
    var part = _weightOf(errors[i] / scale);
    for (var k = 0; k < powers.length; k++, part *= x) {
      powers[k] += part;
      if (k <= degree) products[k] += part * y;
    }
  }
  return LinearEquations.ofPowers(powers, products).solve();
}

Float64List _errorsOf(Curve curve, List<Sample> samples) {
  final errors = Float64List(samples.length);
  for (var i = 0; i < errors.length; i++) {
    final (:x, :y) = samples[i];
    errors[i] = (y - valueOf(curve, x)).abs();
  }
  return errors;
}

/// Returns the median of the distances between [curve] and the [samples].
double medianErrorOf(Curve curve, List<Sample> samples) => medianOf(_errorsOf(curve, samples));

double _weightOf(double error) {
  final divisor = 1 + error * error;
  return 1 / (divisor * divisor);
}

/// Returns the line with the median of all the slopes. Outliers have almost no effect on it.
Curve medianLineOf(List<Sample> samples) {
  final slopes = <double>[];
  for (var i = 0; i < samples.length; i++) {
    final a = samples[i];
    for (var j = i + 1; j < samples.length; j += 3) {
      slopes.add((samples[j].y - a.y) / (samples[j].x - a.x));
    }
  }
  final slope = medianOf(.fromList(slopes));
  return [
    medianOf(.fromList([for (final sample in samples) sample.y - slope * sample.x])),
    slope,
  ];
}
