import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:pure_qr_example/src/code_type.dart';
import 'package:pure_qr_example/src/sweep/lens.dart';
import 'package:pure_qr_example/src/sweep/space.dart';
import 'package:pure_qr_example/src/sweep/sweep_map.dart';

final _lens = Lens(frameSize: const Size(1280, 720), rotation: 90);

/// The width of a code, for a camera that is approximately 1 above the floor.
const _size = 0.05;

/// The number of pages on the floor. Each page has one code with its own text, and three with a text that all pages have.
const _pages = 8;

typedef _Label = ({String text, List<Vec> corners});

/// The codes on the floor. The z is the depth, and the floor is at 1.
List<_Label> _labels() => [
  for (var page = 0; page < _pages; page++)
    for (final (text, x, y) in [('PAGE-$page', 0.0, 0.0), ('LEFT', 0.22, 0.0), ('RIGHT', 0.0, 0.3), ('LOW', 0.22, 0.3)])
      (
        text: text,
        corners: [
          for (final (across, down) in const [(0, 0), (1, 0), (1, 1), (0, 1)])
            Vec((page % 4) * 0.34 + x + across * _size, (page ~/ 4) * 0.45 + y + down * _size, 1),
        ],
      ),
];

/// Returns the codes that a camera at [pose] sees. The decoder misses some of them, and each corner has an error.
List<Sighting> _seenAt(Pose pose, List<_Label> labels, math.Random random) => [
  for (final (:text, :corners) in labels)
    if ([for (final corner in corners) seenFrom(pose, corner)] case final seen
        when seen.every(
          (corner) => corner.z > 0 && corner.x.abs() < corner.z * 0.35 && corner.y.abs() < corner.z * 0.62,
        ))
      if (random.nextDouble() < 0.6)
        Sighting(
          key: text,
          type: CodeType.microQr,
          text: text,
          corners: [
            for (final corner in seen)
              Vec(
                corner.x / corner.z + (random.nextDouble() - 0.5) * 4 * _lens.pixel,
                corner.y / corner.z + (random.nextDouble() - 0.5) * 4 * _lens.pixel,
                1,
              ),
          ],
        ),
];

void main() {
  test('keeps one entry for each of many small codes when a tilted phone moves over them, up and down', () {
    final (labels, map, random) = (_labels(), SweepMap(), math.Random(3));
    final seen = <String>{};
    var offset = Vec.zero;
    for (var i = 0; i < 240; i++) {
      final way = (1 - math.cos(i / 240 * 4 * math.pi)) / 2;
      final wave = math.sin(i / 240 * 14 * math.pi);
      final real = (
        turn: Turn.around(Vec(0.5 + wave * 0.1, wave * 0.1, 0.2)),
        center: Vec(-0.1 + way * 1.4, -0.15 + wave * 0.2, -0.1 + wave * 0.25),
      );
      // The tracker knows the turn well. The position has a small error that grows between two decodes.
      final error = Vec(random.nextDouble() - 0.5, random.nextDouble() - 0.5, 0) * 0.04;
      final sightings = _seenAt(real, labels, random);
      seen.addAll([for (final sighting in sightings) sighting.text]);
      final pose = (turn: real.turn, center: real.center + offset + error);
      final result = map.add(sightings, pose: pose, lens: _lens, at: DateTime(2026), drift: 0.02);
      if (result.pose case final fitted?) offset = fitted.center - real.center;
      if (map.codes.isEmpty) offset = Vec.zero;
    }
    final counts = <String, int>{};
    for (final code in map.codes) {
      counts[code.text] = (counts[code.text] ?? 0) + 1;
    }
    expect(seen, hasLength(_pages + 3));
    for (var page = 0; page < _pages; page++) {
      expect(counts['PAGE-$page'], 1, reason: 'page $page in $counts');
    }
    for (final text in ['LEFT', 'RIGHT', 'LOW']) {
      expect(counts[text], _pages, reason: '$counts');
    }
  });

  test('starts again from the number 1', () {
    final (map, random) = (SweepMap(), math.Random(1));
    const pose = (turn: Turn.none, center: Vec(0.1, 0.2, 0));
    map
      ..add(_seenAt(pose, _labels(), random), pose: pose, lens: _lens, at: DateTime(2026))
      ..clear();
    expect(map.codes, isEmpty);
    map.add(_seenAt(pose, _labels(), random), pose: pose, lens: _lens, at: DateTime(2026));
    expect(map.codes.first.number, 1);
  });
}
