/// The change to another mode that a code makes. A shift is for one character only.
typedef AztecChange = ({AztecMode mode, bool isShift});

/// The code that starts a group of bytes, in the modes [AztecMode.upper], [AztecMode.lower] and [AztecMode.mixed].
const kAztecBinary = 31;

/// The modes of the text of an Aztec code, from the standard ISO/IEC 24778.
///
/// The position of a text in [texts] is its code. An empty text is a code with a function.
enum AztecMode {
  /// The capitals.
  upper([
    '', ' ', 'A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J', 'K', 'L', 'M', 'N', 'O', 'P', 'Q', 'R', 'S', 'T', //
    'U', 'V', 'W', 'X', 'Y', 'Z', '', '', '', '',
  ]),

  /// The lowercase letters.
  lower([
    '', ' ', 'a', 'b', 'c', 'd', 'e', 'f', 'g', 'h', 'i', 'j', 'k', 'l', 'm', 'n', 'o', 'p', 'q', 'r', 's', 't', //
    'u', 'v', 'w', 'x', 'y', 'z', '', '', '', '',
  ]),

  /// The control characters, and some other characters.
  mixed([
    '', ' ', '\x01', '\x02', '\x03', '\x04', '\x05', '\x06', '\x07', '\b', '\t', '\n', '\x0B', '\f', '\r', //
    '\x1B', '\x1C', '\x1D', '\x1E', '\x1F', '@', r'\', '^', '_', '`', '|', '~', '\x7F', '', '', '', '',
  ]),

  /// The punctuation marks. Some codes have two characters.
  punct([
    '', '\r', '\r\n', '. ', ', ', ': ', '!', '"', '#', r'$', '%', '&', "'", '(', ')', '*', '+', ',', '-', '.', //
    '/', ':', ';', '<', '=', '>', '?', '[', ']', '{', '}', '',
  ]),

  /// The digits. A code has only 4 bits.
  digit(['', ' ', '0', '1', '2', '3', '4', '5', '6', '7', '8', '9', ',', '.', '', '']);

  const AztecMode(this.texts);

  /// The text of each code.
  final List<String> texts;

  /// The number of bits of a code.
  int get width => this == digit ? 4 : 5;

  /// `true` if this mode has the code [kAztecBinary].
  bool get hasBinary => this != punct && this != digit;

  /// The codes that change the mode.
  Map<int, AztecChange> get changes => _changes[this]!;

  static const _toPunct = (mode: punct, isShift: true);

  static const _changes = <AztecMode, Map<int, AztecChange>>{
    upper: {
      0: _toPunct,
      28: (mode: lower, isShift: false),
      29: (mode: mixed, isShift: false),
      30: (mode: digit, isShift: false),
    },
    lower: {
      0: _toPunct,
      28: (mode: upper, isShift: true),
      29: (mode: mixed, isShift: false),
      30: (mode: digit, isShift: false),
    },
    mixed: {
      0: _toPunct,
      28: (mode: lower, isShift: false),
      29: (mode: upper, isShift: false),
      30: (mode: punct, isShift: false),
    },
    punct: {31: (mode: upper, isShift: false)},
    digit: {0: _toPunct, 14: (mode: upper, isShift: false), 15: (mode: upper, isShift: true)},
  };
}
