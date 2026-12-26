import 'package:pure_codes/src/barcode/data_bar_bits.dart';
import 'package:pure_codes/src/barcode/data_bar_general.dart';
import 'package:pure_codes/src/barcode/data_bar_omni.dart';
import 'package:pure_codes/src/barcode/data_bar_table.dart';

/// The number of possible sums for the check.
const _checkValues = 211;

/// The number of characters, with the one for the check.
const _minCharacters = 4;
const _maxCharacters = 22;

/// The number of bits of a character.
const _characterBits = 12;

/// The identifiers of the dates that have a short form, and the value for no date.
const _dates = ['11', '13', '15', '17'];
const _noDate = 38400;

/// The start of the data: the bits before the general part, the position of the bits for the size, and the general text.
typedef _Start = ({BitWriter writer, int? sizeAt, String rest});

/// Returns the widths of a GS1 DataBar Expanded from the first bar to the last bar.
///
/// The [text] has the application identifiers with no brackets. Returns `null` if the text is empty or too long, or if it
/// has a character that the format does not have.
List<int>? expandedWidthsOf(String text) {
  if (text.isEmpty) return null;
  final (:writer, :sizeAt, :rest) = _startOf(text);
  int spaceAfter(int bits) => _charactersFor(bits) * _characterBits - bits;
  // Without a general part, the symbol has exactly the necessary space.
  if (sizeAt != null && !writeGeneral(writer, rest, spaceAfter: spaceAfter)) return null;
  final bits = writer.bits;
  final values = [
    for (var i = 0; i < bits.length; i += _characterBits)
      bits.sublist(i, i + _characterBits).fold(0, (value, bit) => 2 * value + bit),
  ];
  final count = values.length + 1;
  if (count > _maxCharacters) return null;
  if (sizeAt != null) {
    values[0] |= (count % 2) << (_characterBits - 1 - sizeAt) | (count > 14 ? 1 : 0) << (_characterBits - 2 - sizeAt);
  }
  return _symbolOf(values);
}

/// Returns the number of characters for [bits], without the one for the check.
int _charactersFor(int bits) {
  final count = (bits + _characterBits - 1) ~/ _characterBits;
  return count < _minCharacters - 1 ? _minCharacters - 1 : count;
}

_Start _startOf(String text) {
  // The first bit is 1 if a different code is next to this one.
  final writer = BitWriter()..add(0, 1);
  final gtin = RegExp(r'^01(\d{14})').firstMatch(text)?.group(1);
  if (gtin == null || withGtinCheck(gtin.substring(0, 13)) != gtin) {
    writer.add(0, 4);
    return (writer: writer, sizeAt: 3, rest: text);
  }
  final rest = text.substring(16);
  if (gtin.startsWith('9')) {
    if (_weightStartOf(writer, gtin, rest) case final start?) return start;
    if (_priceStartOf(writer, gtin, rest) case final start?) return start;
  }
  writer
    ..add(4, 3)
    ..add(int.parse(gtin[0]), 4);
  _addGtin(writer, gtin);
  return (writer: writer, sizeAt: 2, rest: rest);
}

/// Writes the digits 2 to 13 of a GTIN.
void _addGtin(BitWriter writer, String gtin) {
  for (var i = 1; i < 13; i += 3) {
    writer.add(int.parse(gtin.substring(i, i + 3)), 10);
  }
}

/// Returns the start for a product with a weight, and with a date or no date. Returns `null` for a different text.
_Start? _weightStartOf(BitWriter writer, String gtin, String rest) {
  final match = RegExp(r'^3([12])0(\d)0(\d{5})(?:(11|13|15|17)(\d\d)(0[1-9]|1[0-2])([0-2]\d|3[01]))?$')
      .firstMatch(rest);
  if (match == null) return null;
  final isKilogram = match.group(1) == '1';
  final (point, weight) = (int.parse(match.group(2)!), int.parse(match.group(3)!));
  final date = match.group(4);
  final short = date == null ? _shortWeightFor(weight, point: point, isKilogram: isKilogram) : null;
  if (short != null) {
    writer.add(isKilogram ? 4 : 5, 4);
    _addGtin(writer, gtin);
    writer.add(short, 15);
  } else {
    writer.add(56 + 2 * (date == null ? 0 : _dates.indexOf(date)) + (isKilogram ? 0 : 1), 7);
    _addGtin(writer, gtin);
    writer
      ..add(point * 100000 + weight, 20)
      ..add(date == null ? _noDate : _dayOf(match), 16);
  }
  return (writer: writer, sizeAt: null, rest: '');
}

/// Returns the value of 15 bits for a weight, or `null` if the short form does not have it.
int? _shortWeightFor(int weight, {required int point, required bool isKilogram}) => switch ((isKilogram, point)) {
  (true, 3) when weight <= 32767 => weight,
  (false, 2) when weight <= 9999 => weight,
  (false, 3) when weight <= 22767 => weight + 10000,
  _ => null,
};

int _dayOf(RegExpMatch match) {
  final [year, month, day] = [
    for (final group in const [5, 6, 7]) int.parse(match.group(group)!),
  ];
  return (year * 12 + month - 1) * 32 + day;
}

/// Returns the start for a product with a price, and with a currency or no currency. Returns `null` for a different text.
_Start? _priceStartOf(BitWriter writer, String gtin, String rest) {
  final match = RegExp(r'^39(?:2([0-3])|3([0-3])(\d{3}))(.+)$', dotAll: true).firstMatch(rest);
  if (match == null) return null;
  final currency = match.group(3);
  // The two bits after the first 5 are for the size.
  writer.add(currency == null ? 48 : 52, 7);
  _addGtin(writer, gtin);
  writer.add(int.parse((match.group(1) ?? match.group(2))!), 2);
  if (currency != null) writer.add(int.parse(currency), 10);
  return (writer: writer, sizeAt: 6, rest: match.group(4)!);
}

/// Returns the first power of 3 for the check of the character [i]. The character 0 is the check, and has no weight.
int _weightOf(int i, List<int> finders) {
  final pair = i ~/ 2;
  return 8 * (4 * finders[pair] + (pair.isEven ? 0 : 2) + i % 2 - 1);
}

/// Returns the value of the character for the check of the [values].
int _checkOf(List<int> values) {
  final finders = kExpandedSequences[(values.length + 2) ~/ 2 - 2];
  var sum = 0;
  for (final (i, value) in values.indexed) {
    sum += dataBarSumOf(kExpandedCharacters[value], start: _weightOf(i + 1, finders), modulus: _checkValues);
  }
  return _checkValues * (values.length + 1 - _minCharacters) + sum % _checkValues;
}

List<int> _symbolOf(List<int> values) {
  final all = [_checkOf(values), ...values];
  final finders = kExpandedSequences[(all.length + 1) ~/ 2 - 2];
  final widths = [
    // The first space of the guard is a part of the light area.
    1,
    for (final (i, value) in all.indexed)
      if (i.isEven) ...[
        ...kExpandedCharacters[value],
        ...i % 4 == 0 ? kExpandedFinders[finders[i ~/ 2]] : kExpandedFinders[finders[i ~/ 2]].reversed,
      ] else
        ...kExpandedCharacters[value].reversed,
    1,
    1,
  ];
  // If the last element is a space, it is a part of the light area.
  return widths.length.isEven ? widths.sublist(0, widths.length - 1) : widths;
}

/// Returns the number of characters that the [check] gives, or `null` if it is not correct.
int? expandedCountOf(int check) {
  final count = check ~/ _checkValues + _minCharacters;
  return count > _maxCharacters ? null : count;
}

/// Returns the text of the [values], where the first is the check. Returns `null` if they are not correct.
String? expandedTextOf(List<int> values) {
  final data = values.sublist(1);
  if (data.any((value) => value >= 4096) || _checkOf(data) != values.first) return null;
  final bits = BitWriter();
  for (final value in data) {
    bits.add(value, _characterBits);
  }
  final source = BitSource(bits.bits)..read(1);
  final text = _textOf(source);
  return text == null || text.isEmpty ? null : text;
}

String? _textOf(BitSource source) {
  if (source.peek(1) == 1) {
    source.read(3);
    final first = source.read(4);
    return first > 9 ? null : _joined(_gtinOf(source, '$first'), '', readGeneral(source));
  }
  if (source.peek(2) == 0) {
    source.read(4);
    return readGeneral(source);
  }
  if (source.peek(3) == 2) return _shortWeightOf(source);
  if (source.peek(4) == 6) return _priceOf(source);
  return _longWeightOf(source);
}

/// Returns the three parts as one text, or `null` if a part is not correct.
String? _joined(String? gtin, String middle, String? rest) =>
    gtin == null || rest == null ? null : '01$gtin$middle$rest';

String? _gtinOf(BitSource source, String first) {
  final groups = [for (var i = 0; i < 4; i++) source.read(10)];
  if (groups.any((group) => group > 999)) return null;
  return withGtinCheck('$first${[for (final group in groups) '$group'.padLeft(3, '0')].join()}');
}

String? _shortWeightOf(BitSource source) {
  final isKilogram = source.read(4) == 4;
  final gtin = _gtinOf(source, '9');
  final weight = source.read(15);
  final (identifier, value) = switch (isKilogram) {
    true => ('3103', weight),
    false => weight < 10000 ? ('3202', weight) : ('3203', weight - 10000),
  };
  return _joined(gtin, '$identifier${'$value'.padLeft(6, '0')}', '');
}

String? _priceOf(BitSource source) {
  final hasCurrency = source.read(5) == 13;
  source.read(2);
  final gtin = _gtinOf(source, '9');
  final point = source.read(2);
  final currency = hasCurrency ? source.read(10) : 0;
  if (currency > 999) return null;
  final middle = hasCurrency ? '393$point${'$currency'.padLeft(3, '0')}' : '392$point';
  return _joined(gtin, middle, readGeneral(source));
}

String? _longWeightOf(BitSource source) {
  final kind = source.read(7) - 56;
  final gtin = _gtinOf(source, '9');
  final weight = source.read(20);
  final date = source.read(16);
  if (kind < 0 || weight > 999999 || date > _noDate) return null;
  final digits = '${weight % 100000}'.padLeft(6, '0');
  final middle = '3${kind.isEven ? 1 : 2}0${weight ~/ 100000}$digits';
  if (date == _noDate) return _joined(gtin, middle, '');
  final (year, month, day) = (date ~/ 384, date ~/ 32 % 12 + 1, date % 32);
  final parts = [
    for (final part in [year, month, day]) '$part'.padLeft(2, '0'),
  ];
  return _joined(gtin, '$middle${_dates[kind ~/ 2]}${parts.join()}', '');
}
