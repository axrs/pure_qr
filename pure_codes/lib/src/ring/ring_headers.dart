import 'dart:typed_data';

import 'package:pure_codes/src/ring/ring_layout.dart';
import 'package:pure_codes/src/ring/ring_random.dart';

/// The start of the sequence for the headers. The size of the code changes it.
const _seed = 0x52696E67;

/// The smallest number of different modules between two headers of one size, in any orientation.
///
/// Thus a header with 11 wrong modules is still nearest to the correct header. For a larger distance, the search in
/// [_createHeaders] needs much more time.
const kHeaderDistance = 24;

/// The bits of a header, in two words of 32 bits.
typedef _Bits = ({int low, int high});

final Map<int, List<Uint8List>> _cache = {};

/// Returns the headers of the codes with [size] modules on a side, one for each parity level.
///
/// A header has 1 for a dark module, in the order of `headerModulesOf`.
List<Uint8List> ringHeadersOf(int size) => _cache[size] ??= _createHeaders(size);

/// Takes headers from the pseudorandom sequence, and skips each header that is too near to a header before it.
List<Uint8List> _createHeaders(int size) {
  final headers = <Uint8List>[];
  final used = <_Bits>[];
  var random = _seed ^ size;
  while (headers.length < kParityLevels) {
    final header = Uint8List(kHeaderLength);
    for (var i = 0; i < kHeaderLength; i++) {
      random = nextRandom(random);
      header[i] = (random >> 16) & 1;
    }
    final [upright, ...turned] = [for (var i = 0; i < kOrientations; i++) _pack(i, header)];
    if (used.followedBy(turned).any((other) => _distance(upright, other) < kHeaderDistance)) continue;
    headers.add(header);
    used.addAll([upright, ...turned]);
  }
  return headers;
}

/// The number of orientations of a code: 4 turns, and the same 4 turns of its mirror image.
const kOrientations = 8;

/// Returns the index in a header of the module that a camera sees at [position] in [orientation].
///
/// The positions start at the top left corner of the image and go clockwise. The orientation 0 is upright. For the
/// orientations from 4, the code is a mirror image.
int headerIndexOf(int orientation, int position) {
  final index = (position + (orientation & 3) * kHeaderSideLength) % kHeaderLength;
  return orientation < 4 ? index : kHeaderLength - 1 - index;
}

_Bits _pack(int orientation, Uint8List header) {
  var (low, high) = (0, 0);
  for (var i = 0; i < 32; i++) {
    low |= header[headerIndexOf(orientation, i)] << i;
    high |= header[headerIndexOf(orientation, i + 32)] << i;
  }
  return (low: low, high: high);
}

int _distance(_Bits a, _Bits b) => _countBits(a.low ^ b.low) + _countBits(a.high ^ b.high);

int _countBits(int word) {
  final pairs = word - ((word >> 1) & 0x55555555);
  final fours = (pairs & 0x33333333) + ((pairs >> 2) & 0x33333333);
  final bytes = (fours + (fours >> 4)) & 0x0F0F0F0F;
  final halves = bytes + (bytes >> 8);
  return (halves + (halves >> 16)) & 0x3F;
}
