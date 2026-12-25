import 'dart:typed_data';

/// The part of the light of the neighbors that [sharpen] removes.
const _strength = 0.5;

/// Returns [values] with more contrast between a module and its four neighbors.
Float32List sharpen(Float32List values, {required int size}) {
  final out = Float32List(values.length);
  for (var i = 0; i < values.length; i++) {
    final (x, y) = (i % size, i ~/ size);
    final around =
        values[x > 0 ? i - 1 : i] +
        values[x < size - 1 ? i + 1 : i] +
        values[y > 0 ? i - size : i] +
        values[y < size - 1 ? i + size : i];
    out[i] = values[i] + _strength * (values[i] - around / 4);
  }
  return out;
}
