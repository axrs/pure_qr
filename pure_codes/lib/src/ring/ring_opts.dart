import 'package:pure_codes/src/core/error_correction.dart';
import 'package:pure_codes/src/ring/ring_layout.dart';

/// The options of `encodeRing`.
final class RingOpts {
  /// Creates a set of options.
  const RingOpts({this.ecc = .medium, this.size});

  /// The lowest permitted error correction. If there is free space, the code has more.
  final ErrorCorrection ecc;

  /// The number of modules on a side, with the two rings: an even number from 22 to 182.
  ///
  /// If it is `null`, the code has the smallest size that can hold the text.
  final int? size;

  /// Returns a description of the first value that is not valid, or `null` if all the values are valid.
  String? get problem {
    if (size case final value? when value < kMinRingSize || value > kMaxRingSize || value.isOdd) {
      return 'size is $value, but it must be an even number from $kMinRingSize to $kMaxRingSize';
    }
    return null;
  }
}
