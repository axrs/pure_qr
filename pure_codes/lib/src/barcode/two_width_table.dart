/// The characters of a Code 39, in the order of their values. The last one is the start and the end of each code.
const kCode39Characters = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ-. \$/+%*';

/// The elements of the characters of a Code 39: 5 bars and 4 spaces. A bit is 1 for a wide element.
const _code39Bits = [
  0x034, 0x121, 0x061, 0x160, 0x031, 0x130, 0x070, 0x025, 0x124, 0x064, 0x109, //
  0x049, 0x148, 0x019, 0x118, 0x058, 0x00D, 0x10C, 0x04C, 0x01C, 0x103, 0x043,
  0x142, 0x013, 0x112, 0x052, 0x007, 0x106, 0x046, 0x016, 0x181, 0x0C1, 0x1C0,
  0x091, 0x190, 0x0D0, 0x085, 0x184, 0x0C4, 0x0A8, 0x0A2, 0x08A, 0x02A, 0x094,
];

/// The characters of a Codabar. The last four are the start and the end of a code.
const kCodabarCharacters = r'0123456789-$:/.+ABCD';

/// The elements of the characters of a Codabar: 4 bars and 3 spaces.
const _codabarBits = [
  0x03, 0x06, 0x09, 0x60, 0x12, 0x42, 0x21, 0x24, 0x30, 0x48, //
  0x0C, 0x18, 0x45, 0x51, 0x54, 0x15, 0x1A, 0x29, 0x0B, 0x0E,
];

/// The elements of the digits of an Interleaved 2 of 5. The bars have one digit, and the spaces have the next one.
const _itfBits = [0x06, 0x11, 0x09, 0x18, 0x05, 0x14, 0x0C, 0x03, 0x12, 0x0A];

/// The elements of each character of a Code 39. `true` is a wide element.
final List<List<bool>> kCode39Patterns = _patternsOf(_code39Bits, count: 9);

/// The elements of each character of a Codabar.
final List<List<bool>> kCodabarPatterns = _patternsOf(_codabarBits, count: 7);

/// The 5 elements of each digit of an Interleaved 2 of 5.
final List<List<bool>> kItfPatterns = _patternsOf(_itfBits, count: 5);

List<List<bool>> _patternsOf(List<int> bits, {required int count}) => [
  for (final value in bits) [for (var i = count - 1; i >= 0; i--) (value >> i).isOdd],
];
