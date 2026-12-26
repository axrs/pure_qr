import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:pure_qr/pure_qr.dart';
import 'package:pure_qr_example/src/found_code.dart';
import 'package:pure_qr_example/src/frame.dart';
import 'package:pure_qr_example/src/sweep/lens.dart';
import 'package:pure_qr_example/src/sweep/space.dart';
import 'package:pure_qr_example/src/sweep/sweep_tracker.dart';

import 'panel.dart';

const _frameSize = Size(640, 360);
const _rotation = 90;
const _framesPerSecond = 30;
final _start = DateTime(2026);

/// The time of the frame [index].
DateTime _timeOf(int index) =>
    _start.add(Duration(microseconds: index * Duration.microsecondsPerSecond ~/ _framesPerSecond));

/// The result of a sweep: the tracker, and the largest error of a box in each frame, as a part of the size of a code.
typedef _Sweep = ({SweepTracker tracker, List<double> errors});

/// Moves the camera over [panel]. The app decodes each third frame, and the result arrives two frames later.
_Sweep _sweep(
  Panel panel, {
  required int frames,
  required Pose Function(double part) path,
  bool withSensor = true,
  bool Function(int frame)? isBlind,
}) {
  final tracker = SweepTracker();
  final lens = Lens(frameSize: _frameSize, rotation: _rotation);
  final random = math.Random(7);
  final errors = <double>[];
  ({int index, LumaFrame frame})? pending;
  for (var i = 0; i < frames; i++) {
    final pose = path(i / (frames - 1));
    // The sensor has noise and a slow drift of 1 degree in a minute. It reports in a different frame than the map.
    final drift = Turn.around(Vec(0, i / _framesPerSecond * math.pi / 180 / 60, 0));
    final noise = Turn.around(Vec(random.nextDouble() - 0.5, random.nextDouble() - 0.5, 0) * 0.002);
    if (withSensor) {
      final offset = Turn.around(const Vec(0.4, -1.1, 0.7));
      tracker.addTurn(noise.after(pose.turn).after(drift).after(offset), at: _timeOf(i).subtract(frameDelay));
    }
    final frame = panel.photo(pose, size: _frameSize, rotation: _rotation, seed: i);
    tracker.addFrame(frame, lens: lens, at: _timeOf(i));
    if (pending == null && i % 3 == 0) pending = (index: i, frame: frame);
    if (pending case (:final index, :final frame) when i == index + 2) {
      pending = null;
      final options = const QrDecodeOptions(uniqueOnly: false);
      final results = isBlind?.call(index) ?? false
          ? const <QrDecodeResult>[]
          : QrDecoder.decode(lumaImageOf(frame), options: options).valueOrNull ?? const [];
      tracker.addFound([for (final result in results) FoundCode.ofQr(result)], at: _timeOf(index));
    }
    errors.add(_largestError(tracker, panel, pose, lens));
  }
  return (tracker: tracker, errors: errors);
}

/// Returns the largest distance on the screen between a box in the view and its code, as a part of the size of the code.
double _largestError(SweepTracker tracker, Panel panel, Pose real, Lens lens) {
  var largest = 0.0;
  for (final code in tracker.map.codes) {
    final seen = seenFrom(tracker.pose!, code.center);
    if (seen.z <= 0) continue;
    final position = lens.uprightOf(seen);
    if (!(Offset.zero & lens.uprightSize).contains(position)) continue;
    final distances = [
      for (final (i, text) in panel.texts.indexed)
        if (code.text == text)
          if (seenFrom(real, Vec.meanOf(panel.cornersOf(i))) case final point when point.z > 0)
            (lens.uprightOf(point) - position).distance / (panel.size / point.z / lens.pixel),
    ];
    if (distances.isNotEmpty) largest = math.max(largest, distances.reduce(math.min));
  }
  return largest;
}

/// The position along a path that goes to the end and back.
double _thereAndBack(double part) => (1 - math.cos(part * 2 * math.pi)) / 2;

Panel _row({List<String>? texts, double step = 0.5}) {
  final names = texts ?? [for (var i = 0; i < 6; i++) 'RACK-A-$i'];
  return Panel(
    texts: names,
    centers: [for (var i = 0; i < names.length; i++) Offset(i * step, i.isEven ? -0.12 : 0.15)],
  );
}

void _report(String name, _Sweep sweep) {
  final sorted = List.of(sweep.errors)..sort();
  printOnFailure(
    '$name: codes ${sweep.tracker.map.codes.map((code) => '${code.text}×${code.reads}').join(', ')}; '
    'error median ${sorted[sorted.length ~/ 2].toStringAsFixed(3)}, largest ${sorted.last.toStringAsFixed(3)}, '
    'last ${sweep.errors.last.toStringAsFixed(3)}',
  );
}

void main() {
  test('keeps one box for each code when the phone moves along a panel and back', () {
    final sweep = _sweep(
      _row(),
      frames: 180,
      path: (part) => (turn: Turn.none, center: Vec(_thereAndBack(part) * 2.5, 0, 0)),
    );
    _report('along', sweep);
    expect(sweep.tracker.map.codes, hasLength(6));
    expect(sweep.errors.reduce(math.max), lessThan(0.35));
    expect(sweep.errors.last, lessThan(0.15));
  });

  test('keeps the boxes when the phone turns to the side and back', () {
    final sweep = _sweep(
      _row(step: 0.35),
      frames: 150,
      path: (part) => (turn: Turn.around(Vec(0.05, -_thereAndBack(part) * 1.0, 0.1)), center: Vec.zero),
    );
    _report('turn', sweep);
    expect(sweep.tracker.map.codes.length, inInclusiveRange(4, 6));
    expect(sweep.errors.reduce(math.max), lessThan(0.35));
  });

  test('keeps the boxes with a turn, a movement and a changing distance at the same time', () {
    final sweep = _sweep(
      _row(),
      frames: 180,
      path: (part) {
        final way = _thereAndBack(part);
        final wave = math.sin(part * 6 * math.pi);
        return (
          turn: Turn.around(Vec(wave * 0.1, -way * 0.35, wave * 0.15)),
          center: Vec(way * 2.2, wave * 0.08, wave * 0.15),
        );
      },
    );
    _report('all', sweep);
    expect(sweep.tracker.map.codes, hasLength(6));
    expect(sweep.errors.reduce(math.max), lessThan(0.4));
  });

  test('follows the picture over a part with no codes, and knows the codes again', () {
    final panel = Panel(texts: ['LEFT', 'RIGHT'], centers: const [Offset.zero, Offset(2.4, 0)]);
    final sweep = _sweep(
      panel,
      frames: 180,
      path: (part) => (turn: Turn.none, center: Vec(_thereAndBack(part) * 2.4, 0, 0)),
    );
    _report('gap', sweep);
    expect(sweep.tracker.map.codes, hasLength(2));
    final [left, right] = sweep.tracker.map.codes;
    expect((right.center - left.center).length, closeTo(2.4, 0.2));
  });

  test('tells labels with the same text apart by their position', () {
    final sweep = _sweep(
      _row(texts: ['SPARE', 'SPARE', 'PUMP', 'SPARE']),
      frames: 150,
      path: (part) => (turn: Turn.none, center: Vec(_thereAndBack(part) * 1.5, 0, 0)),
    );
    _report('copies', sweep);
    expect(sweep.tracker.map.codes.map((code) => code.text), ['SPARE', 'SPARE', 'PUMP', 'SPARE']);
  });

  test('adds a code on the way back that the decoder did not read on the way there', () {
    final panel = _row();
    final sweep = _sweep(
      panel,
      frames: 180,
      // The decoder reads nothing in the middle of the way there.
      isBlind: (frame) => frame > 25 && frame < 65,
      path: (part) => (turn: Turn.none, center: Vec(_thereAndBack(part) * 2.5, 0, 0)),
    );
    _report('missed', sweep);
    expect(sweep.tracker.map.codes.map((code) => code.text).toSet(), panel.texts.toSet());
    expect(sweep.tracker.map.codes, hasLength(6));
    expect(sweep.errors.last, lessThan(0.25));
  });

  test('follows a movement along a panel on a phone with no sensor', () {
    final sweep = _sweep(
      _row(),
      frames: 180,
      withSensor: false,
      path: (part) => (turn: Turn.none, center: Vec(_thereAndBack(part) * 2.5, 0, 0)),
    );
    _report('no sensor', sweep);
    expect(sweep.tracker.hasSensor, isFalse);
    expect(sweep.tracker.map.codes, hasLength(6));
  });

  test('tells when the phone moves too fast to read codes', () {
    for (final (distance, isTooFast) in [(0.2, false), (1.2, true)]) {
      final sweep = _sweep(_row(), frames: 30, path: (part) => (turn: Turn.none, center: Vec(part * distance, 0, 0)));
      expect(sweep.tracker.isTooFast, isTooFast, reason: 'a movement of $distance in one second');
    }
  });

  test('starts again with an empty map', () {
    final sweep = _sweep(_row(), frames: 12, path: (_) => (turn: Turn.none, center: Vec.zero));
    expect(sweep.tracker.map.codes, isNotEmpty);
    sweep.tracker.clear();
    expect(sweep.tracker.map.codes, isEmpty);
    expect(sweep.tracker.pose, isNull);
    expect(sweep.tracker.isLost, isFalse);
  });
}
