/// A list of bits for a writer.
final class BitWriter {
  /// The bits from the first to the last.
  final List<int> bits = [];

  /// Adds the [count] low bits of [value], with the largest bit first.
  void add(int value, int count) {
    for (var i = count - 1; i >= 0; i--) {
      bits.add((value >> i) & 1);
    }
  }
}

/// Reads numbers from a list of bits.
final class BitSource {
  /// Creates a source for the [_bits].
  BitSource(this._bits);

  final List<int> _bits;
  final List<int> _positions = [0];

  /// The number of bits that the reader did not use.
  int get remaining => _bits.length - _positions.last;

  /// Returns the next [count] bits, and does not move. After the end, the bits are 0.
  int peek(int count) {
    var value = 0;
    for (var i = _positions.last; i < _positions.last + count; i++) {
      value = value * 2 + (i < _bits.length ? _bits[i] : 0);
    }
    return value;
  }

  /// Returns the next [count] bits, and moves after them.
  int read(int count) {
    final value = peek(count);
    _positions.add(_positions.last + count);
    return value;
  }
}
