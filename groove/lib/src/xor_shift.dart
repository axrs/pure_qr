/// A small random generator that gives the same numbers on each platform.
///
/// The writer and the reader must agree on the pilots, the order and the links. `Random` does not promise that.
final class XorShift {
  /// Creates a generator that starts at [seed], which must not be 0.
  XorShift(int seed) : _state = seed;

  int _state;

  /// Gives a number from 0 to [limit] - 1.
  int next(int limit) {
    var x = _state;
    x ^= (x << 13) & 0xFFFFFFFF;
    x ^= x >> 17;
    x ^= (x << 5) & 0xFFFFFFFF;
    _state = x;
    return x % limit;
  }

  /// Puts the [items] in a random order.
  void shuffle(List<int> items) {
    for (var i = items.length - 1; i > 0; i--) {
      final j = next(i + 1);
      final item = items[i];
      items[i] = items[j];
      items[j] = item;
    }
  }
}
