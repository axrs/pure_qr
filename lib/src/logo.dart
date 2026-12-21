import 'dart:math' as math;

import 'package:pure_qr/src/encode_qr.dart';
import 'package:pure_qr/src/image.dart';
import 'package:pure_qr/src/info.dart';
import 'package:pure_qr/src/opts.dart';
import 'package:pure_qr/src/result.dart';
import 'package:pure_qr/src/symbol.dart';

/// The smallest [QrLogo.size].
const kMinLogoSize = 0.05;

/// The largest [QrLogo.size].
const kMaxLogoSize = 0.3;

/// The largest [QrLogo.margin], in modules.
const kMaxLogoMargin = 2.0;

/// A picture in the middle of a styled code.
///
/// The logo hides the modules under it, and the error correction of the code must repair them. Each block of the
/// code can lose code words for a maximum of half of its repair capacity. Use [encode] to get a symbol with an error
/// correction level that is sufficient for the logo.
final class QrLogo {
  /// Creates a logo from [image] pixels, or from an [href] for SVG.
  const QrLogo({this.image, this.href, this.size = 0.2, this.margin = 0.5});

  /// The pixels of the logo. `QrRaster`, `QrPng` and `QrSvg` draw them in a square, with their proportions.
  final QrImage? image;

  /// The address of the logo for SVG, for example a URL or a `data:` URI. If it is not `null`, `QrSvg` uses it in
  /// place of [image]. `QrRaster` and `QrPng` do not read it.
  final String? href;

  /// The side of the logo, as a part of the side of the code without the quiet zone, from 0.05 to 0.3.
  final double size;

  /// The width of the empty area around the logo, in modules, from 0 to 2.
  final double margin;

  /// Returns a description of the first value that is not valid, or `null` if all the values are valid.
  String? get problem {
    if (!(size >= kMinLogoSize && size <= kMaxLogoSize)) {
      return 'the logo size is $size, but it must be $kMinLogoSize to $kMaxLogoSize';
    }
    if (!(margin >= 0 && margin <= kMaxLogoMargin)) {
      return 'the logo margin is $margin, but it must be 0 to $kMaxLogoMargin';
    }
    return image == null ? null : _imageProblem(image!);
  }

  /// Returns the area of the logo and its margin in [symbol], in modules from the top left corner of the code.
  ({double x, double y, double side}) areaIn(QrSymbol symbol) {
    final side = size * symbol.size + 2 * margin;
    final start = (symbol.size - side) / 2;
    return (x: start, y: start, side: side);
  }

  /// Returns `true` if the center of the module at ([x], [y]) of [symbol] is in the area of the logo.
  bool covers(QrSymbol symbol, {required int x, required int y}) {
    final area = areaIn(symbol);
    bool inside(int value, double start) => value + 0.5 > start && value + 0.5 < start + area.side;
    return inside(x, area.x) && inside(y, area.y);
  }

  /// Returns why [symbol] cannot hold this logo, or `null` if it can.
  ///
  /// The logo must not cover a module of a finder pattern, of a timing pattern, or of the format or version
  /// information. In each block, the logo must not cover more than a quarter of the error correction code words.
  String? whyNotIn(QrSymbol symbol) {
    final blockOfWord = <int, int>{};
    for (var y = 0; y < symbol.size; y++) {
      for (var x = 0; x < symbol.size; x++) {
        if (!covers(symbol, x: x, y: y)) continue;
        final role = symbol.roleAt(x: x, y: y);
        if (_isProtected(role)) return 'the logo covers a module of the ${role.name} pattern or information';
        if ((symbol.codeWordAt(x: x, y: y), symbol.blockAt(x: x, y: y)) case (final word?, final block?)) {
          blockOfWord[word] = block;
        }
      }
    }
    return _blockOverBudget(symbol, blockOfWord.values);
  }

  /// Returns a symbol of [text] that holds this logo.
  ///
  /// The function tries each error correction level from the level of [opts]. If no level holds the logo and [opts]
  /// has no version, it then tries the next [_extraVersions] versions with the highest level. The result is a
  /// [QrFailure] with [QrFailureReason.logoTooLarge] if no symbol holds the logo, or the failure of [encodeQR].
  QrResult<QrSymbol> encode({required String text, QrOpts opts = const QrOpts()}) {
    if (problem case final problem?) return QrFailure(.invalidOptions, problem);
    final levels = [
      for (final ecc in ErrorCorrection.values.skip(opts.ecc.index))
        _optionsWith(opts, ecc: ecc, version: opts.version),
    ];
    final (result, last) = _firstFit(text, levels);
    if (result is QrSuccess<QrSymbol> || opts.version != null || last == null) return result;
    final larger = [
      for (var next = last.version + 1; next <= math.min(40, last.version + _extraVersions); next++)
        _optionsWith(opts, ecc: .high, version: next),
    ];
    return _firstFit(text, larger, failure: result).$1;
  }

  /// Returns the first symbol of [text] with the options of [tries] that holds this logo, or a failure. Also returns
  /// the last symbol that does not hold the logo.
  ///
  /// If a symbol cannot hold the text after a symbol that does not hold the logo, the logo is the cause of the failure.
  (QrResult<QrSymbol>, QrSymbol?) _firstFit(String text, List<QrOpts> tries, {QrResult<QrSymbol>? failure}) {
    var (QrResult<QrSymbol>? lastFailure, QrSymbol? last) = (failure, null);
    for (final opts in tries) {
      final result = encodeQR(text: text, opts: opts);
      final symbol = result.valueOrNull;
      if (symbol == null) return (lastFailure ?? result, last);
      final reason = whyNotIn(symbol);
      if (reason == null) return (result, symbol);
      (lastFailure, last) = (QrFailure(.logoTooLarge, reason), symbol);
    }
    return (lastFailure ?? const QrFailure(.logoTooLarge, 'no error correction level holds the logo'), last);
  }
}

QrOpts _optionsWith(QrOpts opts, {required ErrorCorrection ecc, required int? version}) =>
    .new(ecc: ecc, encoding: opts.encoding, version: version, mask: opts.mask);

/// The number of larger versions that [QrLogo.encode] tries.
const _extraVersions = 10;

/// Returns a description of the problem if the data of [image] does not agree with its size and format, or `null`.
String? _imageProblem(QrImage image) {
  final QrImage(:width, :height, :data, :bytesPerRow, :pixelStride) = image;
  final isValid = width > 0 && height > 0 && pixelStride >= image.bytesPerPixel && bytesPerRow > 0;
  if (isValid && data.length >= (height - 1) * bytesPerRow + width * pixelStride) return null;
  return 'the logo image of ${width}x$height does not agree with its data';
}

/// Returns `true` if a logo must not cover a module with [role]. A scanner needs these modules to find the code.
bool _isProtected(QrModuleRole role) => switch (role) {
  .finder || .separator || .timing || .format || .version => true,
  .alignment || .data || .correction || .remainder || .quietZone => false,
};

/// Returns a description of the first block of [symbol] that loses too many code words, or `null`.
///
/// [blocks] has the block of each lost code word.
String? _blockOverBudget(QrSymbol symbol, Iterable<int> blocks) {
  final lost = List.filled(symbol.blocks.length, 0);
  for (final block in blocks) {
    lost[block]++;
  }
  for (final (index, block) in symbol.blocks.indexed) {
    final budget = block.correctionWords ~/ 4;
    if (lost[index] > budget) {
      return 'the logo covers ${lost[index]} code words of block $index, but the budget is $budget';
    }
  }
  return null;
}
