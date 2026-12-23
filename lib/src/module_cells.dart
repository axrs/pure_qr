import 'package:pure_qr/src/logo.dart';
import 'package:pure_qr/src/symbol.dart';

/// The dark modules of a symbol that are not in a finder pattern.
final class ModuleCells {
  /// Creates the modules of [symbol] that [logo] does not hide.
  ModuleCells(this.symbol, {this.logo});

  /// The symbol.
  final QrSymbol symbol;

  /// The logo. The modules under it are not drawn.
  final QrLogo? logo;

  /// The position of each dark module, from the top left module to the right and then down.
  late final List<(int, int)> dark = [
    for (var y = 0; y < symbol.size; y++)
      for (var x = 0; x < symbol.size; x++)
        if (isDark(x, y)) (x, y),
  ];

  /// Returns `true` if the module at ([x], [y]) is dark, is not a part of a finder pattern, and is not under the logo.
  bool isDark(int x, int y) => symbol.isDark(x: x, y: y) && isFree(x, y);

  /// Returns `true` if the module at ([x], [y]) is in the code, is not a part of a finder pattern, and is not under
  /// the logo.
  bool isFree(int x, int y) {
    final role = symbol.roleAt(x: x, y: y);
    if (role == .finder || role == .separator || role == .quietZone) return false;
    return !(logo?.covers(symbol, x: x, y: y) ?? false);
  }
}

/// Returns a number from 0 to 1 that is always the same for the same [x], [y] and [i].
///
/// The number has no relation to the numbers of the modules next to it. It is safe for web, because no value is
/// larger than 2 to the power of 53.
double moduleNoise(int x, int y, int i) {
  var h = ((x + 7) * 73856093) ^ ((y + 13) * 19349663) ^ ((i + 3) * 83492791);
  h = ((h & 0xFFFFFF) * 2654435) & 0xFFFFFF;
  h ^= h >> 11;
  return (h & 0xFFFFFF) / 0xFFFFFF;
}
