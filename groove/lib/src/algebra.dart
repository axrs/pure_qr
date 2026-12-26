import 'dart:typed_data';

/// Gives the inverse of a camera matrix of 3 x 3.
List<double> inverseOf(List<double> m) {
  final [a, b, c, d, e, f, g, h, i] = m;
  return [
    e * i - f * h, c * h - b * i, b * f - c * e, //
    f * g - d * i, a * i - c * g, c * d - a * f, //
    d * h - e * g, b * g - a * h, a * e - b * d,
  ];
}

/// Moves a point through a camera matrix.
(double, double) project(List<double> m, double x, double y) {
  final w = m[6] * x + m[7] * y + m[8];
  return ((m[0] * x + m[1] * y + m[2]) / w, (m[3] * x + m[4] * y + m[5]) / w);
}

/// Creates the rows of a system with [size] unknown numbers. The last column is the right side.
List<Float64List> newSystem(int size) => [for (var i = 0; i < size; i++) Float64List(size + 1)];

/// Adds one measurement to the [system]: the factors multiplied by the unknown numbers give the value.
void addMeasurement(List<Float64List> system, List<double> factors, double value, [double weight = 1]) {
  final size = system.length;
  for (var i = 0; i < size; i++) {
    final row = system[i];
    final factor = weight * factors[i];
    for (var j = 0; j < size; j++) {
      row[j] += factor * factors[j];
    }
    row[size] += factor * value;
  }
}

/// Finds the unknown numbers of the [system]. It does not change the system.
List<double> solve(List<Float64List> system) {
  final rows = [for (final row in system) Float64List.fromList(row)];
  final size = rows.length;
  for (var column = 0; column < size; column++) {
    var best = column;
    for (var i = column + 1; i < size; i++) {
      if (rows[i][column].abs() > rows[best][column].abs()) best = i;
    }
    final pivot = rows[best];
    rows[best] = rows[column];
    rows[column] = pivot;
    if (pivot[column].abs() < 1e-14) return List.filled(size, 0);
    _clear(rows, column);
  }
  return [for (var i = 0; i < size; i++) rows[i][size] / rows[i][i]];
}

void _clear(List<Float64List> rows, int column) {
  final pivot = rows[column];
  for (var i = 0; i < rows.length; i++) {
    if (i == column) continue;
    final factor = rows[i][column] / pivot[column];
    if (factor == 0) continue;
    for (var k = column; k < pivot.length; k++) {
      rows[i][k] -= factor * pivot[k];
    }
  }
}

/// Gives the position of the top of a curve through three values, from -0.5 to 0.5.
double peakOf(double before, double top, double after) {
  final bend = before - 2 * top + after;
  return bend == 0 ? 0 : (0.5 * (before - after) / bend).clamp(-0.5, 0.5);
}
