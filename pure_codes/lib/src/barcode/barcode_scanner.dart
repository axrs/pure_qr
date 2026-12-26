import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_codes/src/barcode/barcode_format.dart';
import 'package:pure_codes/src/barcode/barcode_result.dart';
import 'package:pure_codes/src/barcode/code128_reader.dart';
import 'package:pure_codes/src/barcode/code39_reader.dart';
import 'package:pure_codes/src/barcode/code93_reader.dart';
import 'package:pure_codes/src/barcode/data_bar_reader.dart';
import 'package:pure_codes/src/barcode/deblur.dart';
import 'package:pure_codes/src/barcode/ean_reader.dart';
import 'package:pure_codes/src/barcode/itf_reader.dart';
import 'package:pure_codes/src/barcode/line_elements.dart';
import 'package:pure_codes/src/barcode/line_reading.dart';
import 'package:pure_codes/src/barcode/scan_line.dart';
import 'package:pure_codes/src/core/brightness.dart';
import 'package:pure_codes/src/core/gray_view.dart';
import 'package:pure_codes/src/core/image.dart';
import 'package:pure_codes/src/core/image_point.dart';

/// Returns the number of lines that must give the same text. A check digit alone does not find all the errors.
int _minLinesOf(BarcodeFormat format) => switch (format) {
  // These formats have no check digit.
  .code39 || .codabar || .itf => 3,
  // The check of this format has only 79 values.
  .dataBar => 3,
  _ => 2,
};

/// The contrasts for [LineElements.find]. The first is for noise, and the second is for thin bars with blur.
const _contrasts = [0.3, 0.12];

/// The blur to remove from a line that the scanner cannot read as it is, in modules, and the contrast after that.
const _blurs = [0.55, 0.7, 0.85];
const _deblurredContrast = 0.2;

/// The number of pixels across a line that the slow scan uses.
const _slowWidth = 5;

/// The smallest code is a Code 128 with one character. It has 25 elements, with a space before it.
const _minElements = 26;

/// A code on one line, from its first bar to its last bar.
typedef _Hit = ({BarcodeFormat format, String text, ImagePoint from, ImagePoint to});

typedef _HitsOn = Iterable<_Hit> Function(ScanLine line, GrayView gray);

/// Finds the barcodes of an image with lines in many directions.
final class BarcodeScanner {
  /// Creates a scanner for the [formats].
  BarcodeScanner(this.formats)
    : _hasCode128 = formats.contains(BarcodeFormat.code128) || formats.contains(BarcodeFormat.gs1128),
      _hasItf = formats.contains(BarcodeFormat.itf) || formats.contains(BarcodeFormat.itf14),
      _hasDataBar = formats.contains(BarcodeFormat.dataBar) || formats.contains(BarcodeFormat.dataBarExpanded),
      _eanFormats = {
        // A UPC-A is an EAN-13. For a UPC-E, the scanner must know that the bars are not a part of an EAN-13.
        if (formats.any(const {BarcodeFormat.ean13, BarcodeFormat.upcA, BarcodeFormat.upcE}.contains)) .ean13,
        ...formats.where(const {BarcodeFormat.ean8, BarcodeFormat.upcE}.contains),
      };

  /// The kinds of barcode to look for.
  final Set<BarcodeFormat> formats;

  final bool _hasCode128;
  final bool _hasItf;
  final bool _hasDataBar;

  /// The kinds that [readEan] looks for.
  final Set<BarcodeFormat> _eanFormats;

  /// Returns the codes in [image].
  List<BarcodeResult> scan(CodeImage image, {required bool stopAtFirst}) {
    if (formats.isEmpty) return const [];
    final CodeImage(:width, :height) = image;
    final data = Uint8List(width * height);
    writeBrightness(image, out: data);
    final gray = GrayView(.new(width: width, height: height, data: data, format: .grayscale));
    final clear = _scanLines(gray, _hitsOn, stopAtFirst: stopAtFirst);
    // To remove the blur needs much time, so do it only for an image in which no code is clear.
    return clear.isEmpty ? _scanLines(gray, _hitsOnBlurred, stopAtFirst: stopAtFirst) : clear;
  }

  /// Returns the codes, if [hitsOn] finds the codes on a line.
  List<BarcodeResult> _scanLines(GrayView gray, _HitsOn hitsOn, {required bool stopAtFirst}) {
    final groups = <List<_Hit>>[];
    final spacing = spacingOf(gray.width, gray.height);
    for (final line in scanLinesOf(gray.width, gray.height)) {
      for (final hit in hitsOn(line, gray)) {
        _addTo(groups, hit, spacing: spacing);
      }
      if (stopAtFirst && groups.any(_isCertain)) break;
    }
    final read = groups.where((group) => group.length >= _minLinesOf(group.first.format)).toList();
    return [
      for (final group in read)
        if (formats.contains(group.first.format) && !read.any((other) => _isPartOf(group.first, other.first)))
          _resultOf(group),
    ];
  }

  /// Returns `true` if the other lines cannot show that [group] is only a part of a different code.
  bool _isCertain(List<_Hit> group) =>
      group.length >= _minLinesOf(group.first.format) &&
      !const {BarcodeFormat.upcE, BarcodeFormat.itf}.contains(group.first.format) &&
      formats.contains(group.first.format);

  Iterable<_Hit> _hitsOn(ScanLine line, GrayView gray) {
    final values = line.read(gray);
    for (final contrast in _contrasts) {
      final hits = _readElements(.find(values, contrast: contrast), line);
      if (hits.isNotEmpty) return hits;
    }
    return const [];
  }

  Iterable<_Hit> _hitsOnBlurred(ScanLine line, GrayView gray) {
    final values = line.read(gray, width: _slowWidth);
    final elements = LineElements.find(values, contrast: _contrasts.last);
    if (elements.length < _minElements) return const [];
    final hits = _readElements(elements, line);
    if (hits.isNotEmpty) return hits;
    for (final blur in _blurs) {
      final sharp = deblur(values, sigma: blur * moduleOf(elements));
      final hits = _readElements(.find(sharp, contrast: _deblurredContrast), line);
      if (hits.isNotEmpty) return hits;
    }
    return const [];
  }

  List<_Hit> _readElements(LineElements elements, ScanLine line) {
    if (elements.length < _minElements) return const [];
    final reversed = elements.reversed;
    final end = elements.edges.last;
    return [
      for (final (:format, :text, :first, :count) in _readingsOf(elements))
        (
          format: format,
          text: text,
          from: line.pointAt(elements.edges[first]),
          to: line.pointAt(elements.edges[first + count]),
        ),
      for (final (:format, :text, :first, :count) in _readingsOf(reversed))
        (
          format: format,
          text: text,
          from: line.pointAt(end - reversed.edges[first]),
          to: line.pointAt(end - reversed.edges[first + count]),
        ),
    ];
  }

  Iterable<LineReading> _readingsOf(LineElements elements) sync* {
    for (var first = 1; first + _minElements <= elements.length; first += 2) {
      // A code starts with a thin bar or with a thin space.
      final thin = math.min(elements.widthOf(first), elements.widthOf(first + 1));
      final isStart = elements.widthOf(first - 1) >= 3 * thin;
      final reading = (isStart ? _readingAt(elements, first) : null) ?? _dataBarAt(elements, first);
      if (reading == null) continue;
      yield _withFormat(reading);
      first += reading.count - 1;
    }
  }

  LineReading? _dataBarAt(LineElements elements, int first) {
    if (!_hasDataBar || !canBeDataBar(elements, first)) return null;
    return (formats.contains(BarcodeFormat.dataBar) ? readDataBar(elements, first) : null) ??
        (formats.contains(BarcodeFormat.dataBarExpanded) ? readDataBarExpanded(elements, first) : null);
  }

  LineReading? _readingAt(LineElements elements, int first) =>
      // The first space of a Code 128, an EAN and a UPC has one module.
      (elements.widthOf(first - 1) < 3 * elements.widthOf(first + 1)
          ? null
          : (_hasCode128 ? readCode128(elements, first) : null) ?? readEan(elements, first, formats: _eanFormats)) ??
      (formats.contains(BarcodeFormat.code93) ? readCode93(elements, first) : null) ??
      (formats.contains(BarcodeFormat.code39) ? readCode39(elements, first) : null) ??
      (formats.contains(BarcodeFormat.codabar) ? readCodabar(elements, first) : null) ??
      (_hasItf ? readItf(elements, first) : null);

  /// Returns the reading with the format that the caller asked for, if two formats have the same bars.
  ///
  /// An EAN-13 that starts with 0 is also a UPC-A. An ITF-14 is also an Interleaved 2 of 5.
  LineReading _withFormat(LineReading reading) {
    final (:format, :text, :first, :count) = reading;
    if (format == .ean13 && text.startsWith('0') && formats.contains(BarcodeFormat.upcA)) {
      return (format: .upcA, text: text.substring(1), first: first, count: count);
    }
    if (format == .itf14 && !formats.contains(BarcodeFormat.itf14)) {
      return (format: .itf, text: text, first: first, count: count);
    }
    return reading;
  }
}

/// Returns `true` if [hit] is only the first part of the code [other].
///
/// A line that is not parallel to the code can go out of it before the last bar. After the guard in the middle of an
/// EAN-13, the bars before that position are the same as those of a UPC-E. In an Interleaved 2 of 5, some digits look like
/// the end of the code.
bool _isPartOf(_Hit hit, _Hit other) => switch (hit.format) {
  .upcE => other.format == .ean13 && hit.text.substring(1, 7) == other.text.substring(1, 7),
  .itf =>
    (other.format == .itf || other.format == .itf14) &&
        other.text.length > hit.text.length &&
        other.text.startsWith(hit.text),
  _ => false,
};

/// Adds [hit] to the group of the same code, or to a new group.
///
/// The middle of each line is near the axis of the code between its first and its last bar. Thus the middles of the
/// lines through one code are near each other, for each direction of the lines.
void _addTo(List<List<_Hit>> groups, _Hit hit, {required double spacing}) {
  final reach = math.max(4 * spacing, 0.15 * distanceBetween(hit.from, hit.to));
  bool isNear(_Hit other) => distanceBetween(_middleOf(hit), _middleOf(other)) <= reach;
  final near = [
    for (final group in groups)
      if (group.first.text == hit.text && group.first.format == hit.format && group.any(isNear)) group,
  ];
  groups
    ..removeWhere(near.contains)
    ..add([for (final group in near) ...group, hit]);
}

ImagePoint _middleOf(_Hit hit) => (x: (hit.from.x + hit.to.x) / 2, y: (hit.from.y + hit.to.y) / 2);

BarcodeResult _resultOf(List<_Hit> hits) {
  // The direction from the top to the bottom, for a reader for whom the code goes from left to right.
  final (dx, dy) = hits
      .map((hit) => (hit.to.x - hit.from.x, hit.to.y - hit.from.y))
      .reduce(
        (a, b) => (a.$1 + b.$1, a.$2 + b.$2),
      );
  double depthOf(_Hit hit) => _middleOf(hit).y * dx - _middleOf(hit).x * dy;
  final sorted = [...hits]..sort((a, b) => depthOf(a).compareTo(depthOf(b)));
  return BarcodeResult(
    format: hits.first.format,
    text: hits.first.text,
    corners: [sorted.first.from, sorted.first.to, sorted.last.to, sorted.last.from],
    lines: hits.length,
  );
}
