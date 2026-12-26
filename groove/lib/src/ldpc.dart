import 'dart:typed_data';

import 'xor_shift.dart';

/// An error correction that uses how sure the reader is of each bit.
///
/// It is a repeat-accumulate code. Each check has some data bits and two parity bits that follow each other.
final class Ldpc {
  /// Creates the code for [dataBits] and [checks]. Each check adds one parity bit.
  Ldpc(this.dataBits, this.checks) {
    final slots = _slots();
    final links = [for (var i = 0; i < checks; i++) <int>{}];
    final random = XorShift(0x1234567);
    var next = 0;
    for (var bit = 0; bit < dataBits; bit++) {
      for (var i = 0; i < _degreeOf(bit); i++) {
        var check = slots[next++];
        while (!links[check].add(bit)) {
          check = random.next(checks);
        }
      }
    }
    _store(links);
  }

  /// The number of data bits.
  final int dataBits;

  /// The number of parity bits.
  final int checks;

  /// The bits of all the checks, one check after the other.
  late final Int32List _bits;

  /// The start of each check in [_bits].
  late final Int32List _starts;

  int _degreeOf(int bit) => bit < dataBits * 22 ~/ 100 ? 9 : 3;

  List<int> _slots() {
    var count = 0;
    for (var bit = 0; bit < dataBits; bit++) {
      count += _degreeOf(bit);
    }
    final slots = [for (var i = 0; i < count; i++) i % checks];
    XorShift(0x7654321).shuffle(slots);
    return slots;
  }

  void _store(List<Set<int>> links) {
    final bits = <int>[];
    _starts = Int32List(checks + 1);
    for (var check = 0; check < checks; check++) {
      bits
        ..addAll(links[check])
        ..add(dataBits + check);
      if (check > 0) bits.add(dataBits + check - 1);
      _starts[check + 1] = bits.length;
    }
    _bits = Int32List.fromList(bits);
  }

  /// Gives the data bits with the parity bits after them.
  Uint8List encode(Uint8List data) {
    final coded = Uint8List(dataBits + checks)..setAll(0, data);
    var sum = 0;
    for (var check = 0; check < checks; check++) {
      for (var i = _starts[check]; i < _starts[check + 1]; i++) {
        if (_bits[i] < dataBits) sum ^= data[_bits[i]];
      }
      coded[dataBits + check] = sum;
    }
    return coded;
  }

  /// Finds the bits from [beliefs]: a positive number is a 0, a negative number is a 1, and a large number is sure.
  ///
  /// Returns `null` if the bits do not agree after [rounds].
  Uint8List? decode(Float32List beliefs, {int rounds = 80}) {
    final sums = Float32List.fromList(beliefs);
    final messages = Float32List(_bits.length);
    for (var round = 0; round < rounds; round++) {
      for (var check = 0; check < checks; check++) {
        _update(check, sums, messages);
      }
      if (_agrees(sums)) return Uint8List.fromList([for (final sum in sums) sum < 0 ? 1 : 0]);
    }
    return null;
  }

  void _update(int check, Float32List sums, Float32List messages) {
    var least = 1e9;
    var second = 1e9;
    var leastAt = -1;
    var isOdd = false;
    final end = _starts[check + 1];
    for (var i = _starts[check]; i < end; i++) {
      final value = sums[_bits[i]] - messages[i];
      if (value < 0) isOdd = !isOdd;
      final size = value.abs();
      if (size < least) {
        second = least;
        least = size;
        leastAt = i;
      } else if (size < second) {
        second = size;
      }
    }
    for (var i = _starts[check]; i < end; i++) {
      final value = sums[_bits[i]] - messages[i];
      final size = 0.8 * (i == leastAt ? second : least);
      messages[i] = isOdd != (value < 0) ? -size : size;
      sums[_bits[i]] = value + messages[i];
    }
  }

  bool _agrees(Float32List sums) {
    for (var check = 0; check < checks; check++) {
      var isOdd = false;
      for (var i = _starts[check]; i < _starts[check + 1]; i++) {
        if (sums[_bits[i]] < 0) isOdd = !isOdd;
      }
      if (isOdd) return false;
    }
    return true;
  }
}
