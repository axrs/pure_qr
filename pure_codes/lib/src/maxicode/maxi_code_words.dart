import 'package:pure_codes/src/core/word_field.dart';

/// The arithmetic of the words, with 6 bits for each word.
final WordField _field = WordField(6, polynomial: 0x43);

/// The words of the inner part: 10 with data, and 10 for the error correction.
const kMaxiInnerWords = 10;
const _innerParity = 10;

/// The words of the outer part. Each second word is in the same one of the two blocks.
const _outerWords = 124;

/// The number of words of the outer part with data. The mode 5 has more words for the error correction.
int outerDataOf(int mode) => mode == 5 ? 68 : 84;

/// Returns the 144 words of a code from the [data] of the inner part and of the outer part.
List<int> allWordsOf(List<int> data, {required int mode}) {
  final inner = data.sublist(0, kMaxiInnerWords);
  final outer = data.sublist(kMaxiInnerWords);
  final parity = (_outerWords - outerDataOf(mode)) ~/ 2;
  final blocks = [
    for (var block = 0; block < 2; block++)
      _field.addParity([for (var i = block; i < outer.length; i += 2) outer[i]], parity),
  ];
  return [
    ..._field.addParity(inner, _innerParity),
    for (var i = 0; i < _outerWords; i++) blocks[i % 2][i ~/ 2],
  ];
}

/// The mode of a code, its words with data, and the number of words with damage.
typedef MaxiData = ({int mode, List<int> words, int repairedWords});

/// Repairs the 144 [words]. Returns `null` if there is too much damage.
MaxiData? repairMaxiWords(List<int> words) {
  final inner = _repair(words.sublist(0, kMaxiInnerWords + _innerParity), _innerParity);
  if (inner == null) return null;
  final mode = inner.words.first & 15;
  if (mode < 2 || mode > 5) return null;
  final outer = words.sublist(kMaxiInnerWords + _innerParity);
  final parity = (_outerWords - outerDataOf(mode)) ~/ 2;
  final first = _repair([for (var i = 0; i < _outerWords; i += 2) outer[i]], parity);
  final second = _repair([for (var i = 1; i < _outerWords; i += 2) outer[i]], parity);
  if (first == null || second == null) return null;
  return (
    mode: mode,
    words: [
      ...inner.words.take(kMaxiInnerWords),
      for (var i = 0; i < outerDataOf(mode); i++) (i.isEven ? first : second).words[i ~/ 2],
    ],
    repairedWords: inner.errors + first.errors + second.errors,
  );
}

({List<int> words, int errors})? _repair(List<int> words, int parity) {
  final repaired = _field.repair(words, parity);
  if (repaired == null) return null;
  final errors = words.indexed.where((entry) => entry.$2 != repaired[entry.$1]).length;
  // Two words must stay for the check. Without them, damage can give a wrong text.
  return 2 * errors > parity - 2 ? null : (words: repaired, errors: errors);
}
