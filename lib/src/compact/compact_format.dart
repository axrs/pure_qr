import 'package:pure_qr/src/compact/compact_version.dart';
import 'package:pure_qr/src/info.dart';

/// The size, the error correction level and the mask of a code.
typedef CompactInfo = ({CompactVersion version, ErrorCorrection? ecc, int mask});

/// The numbers of the masks of a Micro QR code in the list of the 8 masks of a QR code.
const _microMasks = [1, 4, 6, 7];

/// The number of the only mask of an rMQR code in the same list.
const _rectangularMask = 4;

/// The masks that the standards add to the format information.
const _microFormatMask = 0x4445;
const _rectangularFormatMasks = [0x1FAB2, 0x20A7B];

/// Returns the number of [mask] in the list of the masks of a QR code.
int qrMaskOf(CompactQrFormat format, int mask) => format == .micro ? _microMasks[mask] : _rectangularMask;

/// The number of masks of a Micro QR code.
int get microMaskCount => _microMasks.length;

/// The information of each code, and its bits for the first copy and for the second copy.
typedef _Entry = ({CompactInfo info, List<int> words});

final Map<CompactQrFormat, List<_Entry>> _entries = {
  .micro: [
    for (final (symbol, (version, ecc)) in [
      for (final version in kMicroVersions)
        for (final ecc in version.levels.keys) (version, ecc),
    ].indexed)
      for (var mask = 0; mask < _microMasks.length; mask++)
        (info: (version: version, ecc: ecc, mask: mask), words: [_microWordOf(symbol << 2 | mask)]),
  ],
  .rectangular: [
    for (final (index, version) in kRectangularVersions.indexed)
      for (final (level, ecc) in version.levels.keys.indexed)
        (
          info: (version: version, ecc: ecc, mask: 0),
          words: [
            // The version information of a QR code has the same error correction.
            for (final mask in _rectangularFormatMasks) QrInfo.versionBits(version: level << 5 | index) ^ mask,
          ],
        ),
  ],
};

int _microWordOf(int data) {
  var rest = data;
  for (var i = 0; i < 10; i++) {
    rest = (rest << 1) ^ (((rest >> 9) & 1) * 0x537);
  }
  return ((data << 10) | (rest & 0x3FF)) ^ _microFormatMask;
}

/// Returns the bits of the format information, for each copy in the code.
List<int> formatWordsOf(CompactInfo info) =>
    _entries[info.version.format]!.firstWhere((entry) => entry.info == info).words;

/// Returns the information that is the nearest to the [bits] of the first copy, and the number of wrong bits.
({CompactInfo info, int wrongBits}) nearestInfo(CompactQrFormat format, int bits) => [
  for (final (:info, :words) in _entries[format]!) (info: info, wrongBits: QrInfo.popcnt(words.first ^ bits)),
].reduce((a, b) => b.wrongBits < a.wrongBits ? b : a);
