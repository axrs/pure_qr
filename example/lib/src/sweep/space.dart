import 'dart:math' as math;

/// A point or a direction in space. In the frame of the camera, x is to the right, y is down and z is into the scene.
class Vec {
  /// Creates a vector.
  const Vec(this.x, this.y, this.z);

  /// The origin.
  static const zero = Vec(0, 0, 0);

  /// The part to the right.
  final double x;

  /// The part down.
  final double y;

  /// The part into the scene.
  final double z;

  /// The sum.
  Vec operator +(Vec other) => Vec(x + other.x, y + other.y, z + other.z);

  /// The difference.
  Vec operator -(Vec other) => Vec(x - other.x, y - other.y, z - other.z);

  /// The product with a number.
  Vec operator *(double factor) => Vec(x * factor, y * factor, z * factor);

  /// The dot product.
  double dot(Vec other) => x * other.x + y * other.y + z * other.z;

  /// The length.
  double get length => math.sqrt(dot(this));

  /// Returns the mean of [points].
  static Vec meanOf(List<Vec> points) => points.fold(zero, (sum, point) => sum + point) * (1 / points.length);
}

/// A turn in space, as a matrix of three rows.
class Turn {
  /// Creates a turn from the rows of its matrix.
  const Turn(this.right, this.down, this.ahead);

  /// Returns the turn of the unit quaternion with the vector part [x], [y], [z] and the scalar part [w].
  factory Turn.ofQuaternion(double x, double y, double z, double w) => Turn(
    Vec(1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)),
    Vec(2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)),
    Vec(2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)),
  );

  /// Returns the turn around the axis [turn] by the angle of its length, in radians.
  factory Turn.around(Vec turn) {
    final angle = turn.length;
    if (angle < 1e-12) return none;
    final axis = turn * (math.sin(angle / 2) / angle);
    return Turn.ofQuaternion(axis.x, axis.y, axis.z, math.cos(angle / 2));
  }

  /// No turn.
  static const none = Turn(Vec(1, 0, 0), Vec(0, 1, 0), Vec(0, 0, 1));

  /// The first row.
  final Vec right;

  /// The second row.
  final Vec down;

  /// The third row.
  final Vec ahead;

  /// The turn back.
  Turn get inverse => Turn(Vec(right.x, down.x, ahead.x), Vec(right.y, down.y, ahead.y), Vec(right.z, down.z, ahead.z));

  /// Turns [point].
  Vec apply(Vec point) => Vec(right.dot(point), down.dot(point), ahead.dot(point));

  /// The turn that does [first], and then this turn.
  Turn after(Turn first) {
    final columns = first.inverse;
    Vec row(Vec own) => Vec(own.dot(columns.right), own.dot(columns.down), own.dot(columns.ahead));
    return Turn(row(right), row(down), row(ahead));
  }

  /// The angle of the turn, in radians.
  double get angle => math.acos(((right.x + down.y + ahead.z - 1) / 2).clamp(-1.0, 1.0));
}

/// The position of the camera in the map: [turn] moves a direction of the map to the frame of the camera.
typedef Pose = ({Turn turn, Vec center});

/// Returns [point] of the map in the frame of the camera at [pose].
Vec seenFrom(Pose pose, Vec point) => pose.turn.apply(point - pose.center);

/// Returns the point of the map for [point] in the frame of the camera at [pose].
Vec placedFrom(Pose pose, Vec point) => pose.turn.inverse.apply(point) + pose.center;

/// The sums of a least squares problem with a small number of unknown values.
class LeastSquares {
  /// Creates a problem with [size] unknown values.
  LeastSquares(int size) : _rows = [for (var i = 0; i < size; i++) List.filled(size + 1, 0)];

  final List<List<double>> _rows;

  /// Adds the equation: the sum of [factors] and the unknown values is [value].
  void add(List<double> factors, double value, {double weight = 1}) {
    for (final (i, row) in _rows.indexed) {
      final scaled = factors[i] * weight;
      if (scaled == 0) continue;
      for (var j = 0; j < factors.length; j++) {
        row[j] += scaled * factors[j];
      }
      row[factors.length] += scaled * value;
    }
  }

  /// Makes all the equations until now less important. A [factor] of 1 has no effect.
  void fade(double factor) {
    for (final row in _rows) {
      for (var j = 0; j < row.length; j++) {
        row[j] *= factor;
      }
    }
  }

  /// Returns the values with the smallest error, or `null` if the equations do not give all of them.
  List<double>? solve() {
    final size = _rows.length;
    final rows = [for (final row in _rows) List.of(row)];
    for (var i = 0; i < size; i++) {
      var best = i;
      for (var k = i + 1; k < size; k++) {
        if (rows[k][i].abs() > rows[best][i].abs()) best = k;
      }
      if (rows[best][i].abs() < 1e-12) return null;
      final pivot = rows[best];
      rows[best] = rows[i];
      rows[i] = pivot;
      for (var k = 0; k < size; k++) {
        if (k == i) continue;
        final factor = rows[k][i] / rows[i][i];
        for (var j = i; j <= size; j++) {
          rows[k][j] -= factor * rows[i][j];
        }
      }
    }
    return [for (var i = 0; i < size; i++) rows[i][size] / rows[i][i]];
  }
}
