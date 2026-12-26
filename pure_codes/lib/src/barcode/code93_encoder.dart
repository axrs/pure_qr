import 'package:pure_codes/src/barcode/code93_table.dart';

/// Returns the widths of the bars and the spaces of a Code 93 for [text].
///
/// Returns `null` if the text is empty, or if it has a character that is not in ASCII.
List<int>? code93WidthsOf(String text) {
  final values = <int>[];
  for (final code in text.codeUnits) {
    final own = code93ValuesOf(code);
    if (own == null) return null;
    values.addAll(own);
  }
  if (values.isEmpty) return null;
  return [
    ...kCode93Guard,
    for (final value in values.followedBy(code93ChecksOf(values))) ...kCode93Widths[value],
    ...kCode93Guard,
    1,
  ];
}
