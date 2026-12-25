import 'package:pure_codes/src/barcode/code128_table.dart';

/// The character that separates two elements of a GS1-128.
const kGroupSeparator = '\u001D';

/// The symbols from a position to the end of the text: the first [values], and then those of [next].
final class _Rest {
  _Rest(this.values, _Rest this.next) : length = values.length + next.length;

  const _Rest.end() : length = 0, values = const [], next = null;

  final int length;
  final List<int> values;
  final _Rest? next;
}

/// Returns the widths of the bars and the spaces of a Code 128 for [text].
///
/// The code has the smallest number of symbols. If [isGs1] is `true`, it starts with FNC1, and each group separator is
/// also FNC1. Returns `null` if the text is empty, or if it has a character that is not in ASCII.
List<int>? code128WidthsOf(String text, {required bool isGs1}) {
  final best = _bestSymbols(text, isGs1: isGs1);
  if (text.isEmpty || best == null) return null;
  final values = [best.set.startValue, if (isGs1) kCode128Fnc1];
  for (_Rest? rest = best.rest; rest != null; rest = rest.next) {
    values.addAll(rest.values);
  }
  return [
    for (final value in values.followedBy([code128CheckOf(values)])) ...kCode128Widths[value],
    ...kCode128Stop,
  ];
}

/// Returns the shortest list of symbols for [text], and the set that it starts with.
({Code128Set set, _Rest rest})? _bestSymbols(String text, {required bool isGs1}) {
  const end = _Rest.end();
  // The best symbols for the text from the next position, and from the position after it, for each set.
  var after = <Code128Set, _Rest>{for (final set in Code128Set.values) set: end};
  var afterPair = <Code128Set, _Rest>{};
  for (var i = text.length - 1; i >= 0; i--) {
    final here = _withSwitches({
      for (final set in Code128Set.values)
        if (_symbolsAt(text, i, set, isGs1: isGs1) case (:final values, :final count)?)
          if ((count == 1 ? after : afterPair)[set] case final next?) set: _Rest(values, next),
    });
    (after, afterPair) = (here, after);
  }
  final starts = after.entries.toList()..sort((a, b) => a.value.length.compareTo(b.value.length));
  return starts.isEmpty ? null : (set: starts.first.key, rest: starts.first.value);
}

/// Adds the possibility to change to another set first.
Map<Code128Set, _Rest> _withSwitches(Map<Code128Set, _Rest> direct) {
  final best = <Code128Set, _Rest>{};
  for (final set in Code128Set.values) {
    for (final MapEntry(key: other, value: rest) in direct.entries) {
      final option = other == set ? rest : _Rest([other.switchValue], rest);
      final known = best[set];
      if (known == null || option.length < known.length) best[set] = option;
    }
  }
  return best;
}

/// Returns the symbols of [set] for the text at [i], and the number of characters that they have.
({List<int> values, int count})? _symbolsAt(String text, int i, Code128Set set, {required bool isGs1}) {
  if (isGs1 && text[i] == kGroupSeparator) return (values: const [kCode128Fnc1], count: 1);
  if (set == .c) {
    final (first, second) = (_digitAt(text, i), _digitAt(text, i + 1));
    return first == null || second == null ? null : (values: [10 * first + second], count: 2);
  }
  final unit = text.codeUnitAt(i);
  if (set.valueOf(unit) case final value?) return (values: [value], count: 1);
  final shifted = (set == .a ? Code128Set.b : Code128Set.a).valueOf(unit);
  return shifted == null ? null : (values: [kCode128Shift, shifted], count: 1);
}

int? _digitAt(String text, int i) {
  if (i >= text.length) return null;
  final digit = text.codeUnitAt(i) - 0x30;
  return digit >= 0 && digit <= 9 ? digit : null;
}
