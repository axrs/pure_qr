import 'dart:math' as math;

import 'package:pure_codes/src/barcode/line_elements.dart';
import 'package:pure_codes/src/barcode/line_hit.dart';
import 'package:pure_codes/src/barcode/line_reading.dart';
import 'package:pure_codes/src/core/image_point.dart';

/// The numbers that the format can hold.
const _minValue = 3;
const _maxValue = 131070;

/// The widths of the bars and of a space, in modules.
const _narrow = 1;
const _wide = 3;
const _space = 2;

/// The numbers of bars that the reader accepts. With fewer bars, almost each group of lines would be a code.
const _minBars = 4;
const _maxBars = 16;

/// The number of elements of the shortest code that the reader accepts, with the space before it.
const kMinPharmacodeElements = 2 * _minBars;

/// The smallest light area at the two ends, as a number of spaces.
const _minQuiet = 2.5;

/// The largest difference between an element and its correct width, in modules.
const _tolerance = 0.55;

/// The smallest number of bars in all the lines through a code. A code with few bars needs more lines.
const _minStrength = 60;

/// The smallest height of the bars, in modules and as a part of the width of the code.
const _minBarModules = 8;
const _minBarPart = 0.2;

/// The largest sine of the angle between the first bar and the last bar.
const _maxSine = 0.35;

/// The smallest part of the lines that must start and end on the straight sides of the code.
const _minStraightPart = 0.7;

/// Returns the widths of the bars and the spaces for a number, or `null` if the format cannot hold the [text].
List<int>? pharmacodeWidthsOf(String text) {
  final value = RegExp(r'^\d{1,6}$').hasMatch(text) ? int.parse(text) : 0;
  if (value < _minValue || value > _maxValue) return null;
  final bars = <int>[];
  for (var rest = value; rest > 0; rest = (rest - (rest.isEven ? 2 : 1)) ~/ 2) {
    bars.add(rest.isEven ? _wide : _narrow);
  }
  return [
    for (final (i, bar) in bars.reversed.indexed) ...[if (i > 0) _space, bar],
  ];
}

/// Reads the Pharmacode whose first bar is the element [first]. Returns `null` if there is none.
LineReading? readPharmacode(LineElements elements, int first) {
  final space = first + 1 < elements.length ? elements.widthOf(first + 1) : 0.0;
  if (space <= 0 || elements.widthOf(first - 1) < _minQuiet * space) return null;
  var end = first + 1;
  while (end + 1 < elements.length && elements.widthOf(end) < 1.5 * space) {
    end += 2;
  }
  final count = end - first;
  final bars = count ~/ 2 + 1;
  if (bars < _minBars || bars > _maxBars) return null;
  // The code must have a light area after its last bar, and not only the side of the image.
  if (end >= elements.length || elements.widthOf(end) < _minQuiet * space) return null;
  final text = _numberOf([for (var i = first; i < end; i++) elements.widthOf(i)]);
  return text == null ? null : (format: .pharmacode, text: text, first: first, count: count);
}

String? _numberOf(List<double> widths) {
  final spaces = [for (var i = 1; i < widths.length; i += 2) widths[i]];
  final space = spaces.reduce((a, b) => a + b) / spaces.length;
  final isWide = [for (var i = 0; i < widths.length; i += 2) widths[i] > space];
  final modules = isWide.fold(0, (sum, isWide) => sum + (isWide ? _wide : _narrow)) + _space * spaces.length;
  final module = widths.reduce((a, b) => a + b) / modules;
  // The ink makes each bar wider, and each space narrower by the same width.
  final gain = _space - space / module;
  for (final (i, width) in widths.indexed) {
    final expected = i.isOdd ? _space - gain : (isWide[i ~/ 2] ? _wide : _narrow) + gain;
    if ((width / module - expected).abs() > _tolerance) return null;
  }
  return gain.abs() > _tolerance ? null : '${_valueOf(isWide)}';
}

int _valueOf(List<bool> isWide) => isWide.fold(0, (value, isWide) => 2 * value + (isWide ? 2 : 1));

/// Returns the number that the bars of the number [text] have from right to left.
String mirroredPharmacode(String text) {
  final widths = pharmacodeWidthsOf(text) ?? const [];
  return '${_valueOf([for (var i = widths.length - 1; i >= 0; i -= 2) widths[i] == _wide])}';
}

/// Returns [hit] in the direction in which its number is not larger than the number in the opposite direction.
///
/// A Pharmacode does not show its direction. With this rule, all the lines through one code give the same number.
LineHit orderedPharmacode(LineHit hit) {
  final other = mirroredPharmacode(hit.text);
  return int.parse(other) < int.parse(hit.text) ? _turnedTo(hit, other) : hit;
}

/// Returns the [hits] of one code in the direction from left to right, or from top to bottom if the code is upright.
List<LineHit> _uprightOf(List<LineHit> hits) {
  final text = hits.first.text;
  final other = mirroredPharmacode(text);
  final aligned = _alignedOf(hits);
  final sum = aligned.map(_directionOf).reduce((a, b) => (a.$1 + b.$1, a.$2 + b.$2));
  final isVertical = sum.$1.abs() < math.tan(math.pi / 12) * sum.$2.abs();
  final isUpright = isVertical ? sum.$2 > 0 : sum.$1 > 0;
  return isUpright ? aligned : [for (final hit in aligned) _turnedTo(hit, other)];
}

/// Returns `true` if the first bar and the last bar are long, straight and parallel.
///
/// Many small areas of a printed text or of a QR code have the widths of a Pharmacode, but only on a short distance.
bool _hasLongBars(List<LineHit> group) {
  final hits = _alignedOf(group);
  final length = distanceBetween(hits.first.from, hits.first.to);
  final widths = pharmacodeWidthsOf(group.first.text) ?? const [];
  final module = length / widths.fold(0, (sum, width) => sum + width);
  final left = _sideOf([for (final hit in hits) hit.from], hits.first, module: module);
  final right = _sideOf([for (final hit in hits) hit.to], hits.first, module: module);
  final shortest = math.max(_minBarModules * module, _minBarPart * length);
  final sine = (left.x * right.y - left.y * right.x).abs() / math.max(_lengthOf(left) * _lengthOf(right), 1);
  return sine < _maxSine && _lengthOf(left) >= shortest && _lengthOf(right) >= shortest;
}

/// Returns the vector along the side of a code with the ends [points] of the lines, or zero if they are not on one line.
ImagePoint _sideOf(List<ImagePoint> points, LineHit hit, {required double module}) {
  final (x, y) = _directionOf(hit);
  double heightOf(ImagePoint point) => point.y * x - point.x * y;
  final sorted = [...points]..sort((a, b) => heightOf(a).compareTo(heightOf(b)));
  // The first and the last points can be wrong lines, so they are not a part of the side.
  final skipped = sorted.length ~/ 10;
  final top = sorted[skipped];
  final side = _vectorOf(top, sorted[sorted.length - 1 - skipped]);
  final straight = points.where((point) => _isOnLine(_vectorOf(top, point), side, module)).length;
  return straight >= _minStraightPart * points.length ? side : (x: 0, y: 0);
}

ImagePoint _vectorOf(ImagePoint from, ImagePoint to) => (x: to.x - from.x, y: to.y - from.y);

double _lengthOf(ImagePoint vector) => math.sqrt(vector.x * vector.x + vector.y * vector.y);

/// Returns `true` if the distance from [point] to the line through zero in the direction [line] is small.
bool _isOnLine(ImagePoint point, ImagePoint line, double module) =>
    (point.x * line.y - point.y * line.x).abs() < module * _lengthOf(line);

/// Returns the hits in the direction of the first one.
///
/// A number with the same bars in the two directions can have hits in the two directions.
List<LineHit> _alignedOf(List<LineHit> hits) {
  final (x, y) = _directionOf(hits.first);
  return [
    for (final hit in hits)
      if (_directionOf(hit) case (final dx, final dy)) dx * x + dy * y < 0 ? turned(hit) : hit,
  ];
}

/// Returns the codes of [groups], where each group has the hits with one number at one position.
///
/// A line through only some of the bars also gives a number. The full code has more bars and more hits, so the function
/// removes each weaker group near it. It also removes each group near a code of the [others], which have a check.
List<List<LineHit>> pharmacodesOf(List<List<LineHit>> groups, {required List<List<LineHit>> others}) {
  final sorted = groups.where((group) => _strengthOf(group) >= _minStrength && _hasLongBars(group)).toList()
    ..sort((a, b) => _strengthOf(b).compareTo(_strengthOf(a)));
  final kept = <List<LineHit>>[];
  for (final group in sorted) {
    if (![...kept, ...others].any((other) => _isNear(group.first, other.first))) kept.add(group);
  }
  return kept.map(_uprightOf).toList();
}

/// Returns the number of bars in all the lines of a group.
int _strengthOf(List<LineHit> group) => group.length * _barsOf(group.first.text);

int _barsOf(String text) => (int.parse(text) + 1).bitLength - 1;

bool _isNear(LineHit hit, LineHit other) =>
    distanceBetween(middleOf(hit), middleOf(other)) < distanceBetween(other.from, other.to);

LineHit _turnedTo(LineHit hit, String text) => (format: hit.format, text: text, from: hit.to, to: hit.from);

(double, double) _directionOf(LineHit hit) => (hit.to.x - hit.from.x, hit.to.y - hit.from.y);
