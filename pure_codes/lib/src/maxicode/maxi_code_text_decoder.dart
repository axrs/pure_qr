import 'package:pure_codes/src/core/text_parts.dart';
import 'package:pure_codes/src/maxicode/maxi_code_sets.dart';

/// Returns the text of the [words], or `null` if they are not correct.
String? maxiTextOf(List<int> words) => joinParts(_partsOf(words));

/// The set for all the next characters, and the set `shifted` for the next `left` characters.
typedef _State = ({int set, int shifted, int left});

Iterable<TextPart> _partsOf(List<int> words) sync* {
  _State state = (set: 0, shifted: 0, left: 0);
  for (var i = 0; i < words.length; i++) {
    final (:set, :shifted, :left) = state;
    final meaning = kMaxiSets[left > 0 ? shifted : set][words[i]];
    if (left > 0) state = (set: set, shifted: shifted, left: left - 1);
    if (meaning < 256) {
      yield partOf([meaning]);
    } else if (meaning == MaxiControl.characterSet) {
      final (:value, :length) = _numberAt(words, i + 1);
      yield value == null ? kErrorPart : (bytes: const [], characterSet: value);
      i += length;
    } else if (meaning == MaxiControl.number) {
      yield i + 5 < words.length ? partOf(_digitsOf(words.sublist(i + 1, i + 6))) : kErrorPart;
      i += 5;
    } else {
      state = _next(state, meaning);
    }
  }
}

/// Returns the state after a control that changes the set, or [state] for a value with no meaning.
_State _next(_State state, int meaning) => switch (meaning) {
  MaxiControl.pad => state,
  MaxiControl.twoFromA => (set: state.set, shifted: 0, left: 2),
  MaxiControl.threeFromA => (set: state.set, shifted: 0, left: 3),
  _ when meaning >= MaxiControl.shift(0) => (set: state.set, shifted: meaning - MaxiControl.shift(0), left: 1),
  _ => (set: meaning - MaxiControl.latch(0), shifted: 0, left: 0),
};

List<int> _digitsOf(List<int> words) =>
    '${words.fold(0, (value, word) => value * 64 + word)}'.padLeft(9, '0').codeUnits;

/// Reads the number of a character set at the position [i]. The first bits give the number of words.
({int? value, int length}) _numberAt(List<int> words, int i) {
  if (i >= words.length) return (value: null, length: 0);
  final first = words[i];
  final (length, bits) = switch (first) {
    < 32 => (1, first),
    < 48 => (2, first & 15),
    < 56 => (3, first & 7),
    _ => (4, first & 3),
  };
  if (i + length > words.length) return (value: null, length: length);
  final rest = words.sublist(i + 1, i + length);
  return (value: rest.fold<int>(bits, (value, word) => value * 64 + word), length: length);
}
