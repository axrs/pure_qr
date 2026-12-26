import 'dart:typed_data';

/// Finds the factors that give the smallest sum of the squares of the errors, for samples that are not exact.
///
/// Each sample has some inputs. The result of a sample is the sum of its inputs, each multiplied by its factor.
final class LinearEquations {
  /// Creates equations for [count] factors, with no samples.
  LinearEquations(int count) : _rows = [for (var i = 0; i < count; i++) List.filled(count + 1, 0)];

  /// Creates the equations for the factors of a polynomial.
  ///
  /// The sums are those of the [powers] of the positions, and of the [products] of the powers and the results.
  LinearEquations.ofPowers(Float64List powers, Float64List products)
    : _rows = [
        for (var i = 0; i < products.length; i++)
          [for (var j = 0; j < products.length; j++) powers[i + j], products[i]],
      ];

  /// The equations. The last column is the right side.
  final List<List<double>> _rows;

  /// Adds a sample. A sample with a larger [weight] is more important.
  void add(List<double> inputs, double result, double weight) {
    for (final (i, row) in _rows.indexed) {
      final factor = weight * inputs[i];
      for (var j = 0; j < inputs.length; j++) {
        row[j] += factor * inputs[j];
      }
      row.last += factor * result;
    }
  }

  /// Returns the factors, with the method of Gauss and Jordan. Returns `null` if there is no single solution.
  ///
  /// The function changes the equations, so call it only one time.
  List<double>? solve() {
    for (var i = 0; i < _rows.length; i++) {
      final best = [
        for (var j = i; j < _rows.length; j++) j,
      ].reduce((a, b) => _rows[a][i].abs() >= _rows[b][i].abs() ? a : b);
      final pivot = _rows[best];
      _rows[best] = _rows[i];
      _rows[i] = pivot;
      if (pivot[i].abs() < 1e-12) return null;
      for (final row in _rows) {
        if (!identical(row, pivot)) _subtract(row, pivot, column: i);
      }
    }
    return [for (final (i, row) in _rows.indexed) row.last / row[i]];
  }

  static void _subtract(List<double> row, List<double> pivot, {required int column}) {
    final factor = row[column] / pivot[column];
    for (var j = column; j < row.length; j++) {
      row[j] -= factor * pivot[j];
    }
  }
}
