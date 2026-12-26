import 'dart:typed_data';

/// Returns the value in the middle of [values], if they are in order. See [valueAtRank].
double medianOf(Float64List values) => valueAtRank(values, values.length ~/ 2);

/// Returns the value that has the position [rank] if the [values] are in order.
///
/// The function changes the order of the values. It is much faster than a sort, because it does not put all of them in
/// order.
double valueAtRank(Float64List values, int rank) {
  var (first, last) = (0, values.length - 1);
  while (first < last) {
    final (:low, :high) = _split(values, first, last);
    if (rank > high && rank < low) break;
    (first, last) = rank <= high ? (first, high) : (low, last);
  }
  return values[rank];
}

/// Moves the small values from [first] to [last] before the large ones.
///
/// After this, the values up to `high` are not larger than those from `low`. The values between them are equal.
({int low, int high}) _split(Float64List values, int first, int last) {
  final pivot = values[(first + last) >> 1];
  var (low, high) = (first, last);
  while (low <= high) {
    while (values[low] < pivot) {
      low++;
    }
    while (values[high] > pivot) {
      high--;
    }
    if (low > high) break;
    final value = values[low];
    values[low++] = values[high];
    values[high--] = value;
  }
  return (low: low, high: high);
}
