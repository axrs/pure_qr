import 'package:pure_qr/src/bitmap.dart';
import 'package:pure_qr/src/info.dart';

/// The parameters that a code has in its own modules.
typedef CodeInfo = ({int version, int mask, ErrorCorrection ecc});

/// The smallest version that has version information. The size of the code gives the smaller versions.
const _firstWrittenVersion = 7;

/// The number of wrong bits that the error correction of the information can repair.
const _maxWrongBits = 3;

const _masks = 8;

/// All the formats: the 8 masks for each error correction level.
final List<({ErrorCorrection ecc, int mask})> _formats = [
  for (final ecc in ErrorCorrection.values)
    for (var mask = 0; mask < _masks; mask++) (ecc: ecc, mask: mask),
];

/// The format information of each element of [_formats].
final List<int> _formatWords = [
  for (final (:ecc, :mask) in _formats) QrInfo.formatBits(ecc: ecc, maskIdx: mask),
];

/// All the values of the version information.
final List<int> _versions = [
  for (var version = _firstWrittenVersion; version <= 40; version++) QrInfo.versionBits(version: version),
];

/// Reads the version, the mask and the error correction level of [code].
///
/// Throws an [Exception] if the two copies of the information have too many wrong bits.
CodeInfo readCodeInfo(Bitmap code) {
  final size = code.height;
  final format = _findNearest(_formatWords, _readBits(code, _formatCopy1), _readBits(code, _formatCopy2(size)));
  if (format == null) throw Exception('invalid format pattern');
  final (:ecc, :mask) = _formats[format];
  final version = (size - 17) ~/ 4;
  if (version >= _firstWrittenVersion) _checkVersion(code, expected: version);
  return (version: version, mask: mask, ecc: ecc);
}

/// Returns `true` if [code] has correct format information and the version of its size.
bool hasCodeInfo(Bitmap code) {
  try {
    readCodeInfo(code);
    return true;
  } on Exception {
    return false;
  }
}

void _checkVersion(Bitmap code, {required int expected}) {
  final positions = _versionCopy1(code.height);
  final copy1 = _readBits(code, positions);
  final copy2 = _readBits(code, [for (final position in positions) (x: position.y, y: position.x)]);
  final index = _findNearest(_versions, copy1, copy2);
  if (index == null) throw Exception('invalid version pattern');
  if (index + _firstWrittenVersion != expected) throw Exception('invalid version size');
}

/// Returns the index of the word that is nearest to one of the copies, or `null` if no word is near.
int? _findNearest(List<int> words, int copy1, int copy2) {
  var nearest = 0;
  var fewest = _maxWrongBits + 1;
  for (final (index, word) in words.indexed) {
    for (final copy in [copy1, copy2]) {
      final wrongBits = QrInfo.popcnt(copy ^ word);
      if (wrongBits >= fewest) continue;
      fewest = wrongBits;
      nearest = index;
    }
  }
  return fewest <= _maxWrongBits ? nearest : null;
}

int _readBits(Bitmap code, List<BitmapPoint> positions) =>
    positions.fold(0, (bits, position) => (bits << 1) | (code.get(x: position.x, y: position.y) ? 1 : 0));

/// The positions of the format information around the top left finder pattern, from the first bit to the last bit.
const List<BitmapPoint> _formatCopy1 = [
  (x: 0, y: 8), (x: 1, y: 8), (x: 2, y: 8), (x: 3, y: 8), (x: 4, y: 8), (x: 5, y: 8), (x: 7, y: 8), (x: 8, y: 8), //
  (x: 8, y: 7), (x: 8, y: 5), (x: 8, y: 4), (x: 8, y: 3), (x: 8, y: 2), (x: 8, y: 1), (x: 8, y: 0),
];

List<BitmapPoint> _formatCopy2(int size) => [
  for (var y = size - 1; y >= size - 7; y--) (x: 8, y: y),
  for (var x = size - 8; x < size; x++) (x: x, y: 8),
];

/// The positions of the version information at the top right. The other copy is the transpose of this copy.
List<BitmapPoint> _versionCopy1(int size) => [
  for (var y = 5; y >= 0; y--)
    for (var x = size - 9; x >= size - 11; x--) (x: x, y: y),
];
