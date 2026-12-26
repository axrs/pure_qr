import 'dart:math' as math;

import '../code_type.dart';
import 'lens.dart';
import 'pose_fit.dart';
import 'space.dart';

/// The smallest and the largest distance of a new code, as a part of the distance of the codes near it.
const _nearest = 0.4;
const _farthest = 2.5;

/// The part of the earlier views that stays in the position of a code after each view.
const _memory = 0.97;

/// Two codes with the same text are different if they are this part of their size away from each other, or more.
const _ownArea = 0.7;

/// A code in the map.
class PlacedCode {
  PlacedCode._({
    required this.number,
    required this.key,
    required this.type,
    required this.text,
    required List<Vec> corners,
    required this.foundAt,
  }) : _corners = corners,
       seenAt = foundAt,
       _views = _startViews(corners);

  /// The number of the code, from 1, in the sequence of the finds.
  final int number;

  /// The value of `FoundCode.key`. Two codes in the map can have the same key, if they have the same text.
  final String key;

  /// The kind of code.
  final CodeType type;

  /// The text of the code.
  final String text;

  /// The time of the first read.
  final DateTime foundAt;

  /// The time of the last read.
  DateTime seenAt;

  /// The number of reads.
  int reads = 1;

  List<Vec> _corners;
  List<LeastSquares> _views;

  /// The corners in the map: top left, top right, bottom right, bottom left.
  List<Vec> get corners => _corners;

  /// The center in the map.
  Vec get center => Vec.meanOf(_corners);

  /// The length of the longest side.
  double get size => sizeOf(_corners);

  /// The start of the sums. It keeps each corner near its first position until the camera sees it from other sides.
  static List<LeastSquares> _startViews(List<Vec> corners) => [
    for (final corner in corners)
      LeastSquares(3)
        ..add(const [1, 0, 0], corner.x, weight: 30)
        ..add(const [0, 1, 0], corner.y, weight: 30)
        ..add(const [0, 0, 1], corner.z, weight: 30),
  ];

  void _moveTo(List<Vec> corners) {
    _corners = corners;
    _views = _startViews(corners);
  }

  /// Uses the directions of [sighting] from [pose] to make the position better. The point of a corner is where the lines
  /// of all the views meet.
  void _refine(Sighting sighting, Pose pose, Lens lens) {
    final deviation = lens.pixel * 3;
    final back = pose.turn.inverse;
    final next = <Vec>[];
    for (final (i, seen) in sighting.corners.indexed) {
      final distance = math.max(seenFrom(pose, _corners[i]).z, 1e-3);
      final weight = sighting.weights[i] / (deviation * deviation * distance * distance);
      // One line across the view, and one line down.
      final across = back.apply(Vec(1, 0, -seen.x));
      final down = back.apply(Vec(0, 1, -seen.y));
      _views[i]
        ..fade(_memory)
        ..add([across.x, across.y, across.z], across.dot(pose.center), weight: weight)
        ..add([down.x, down.y, down.z], down.dot(pose.center), weight: weight);
      final point = _views[i].solve();
      if (point == null) return;
      next.add(Vec(point[0], point[1], point[2]));
    }
    _corners = next;
  }
}

/// The result of one frame: the corrected position of the camera, or `null` if no code was in the map, and the new codes.
typedef MapUpdate = ({Pose? pose, List<PlacedCode> added});

/// The positions of all the codes of a sweep.
///
/// The unit of length is the distance to the first code. The map does not know the real size of a code.
class SweepMap {
  final List<PlacedCode> _codes = [];
  int _count = 0;

  /// The codes, the first find first.
  List<PlacedCode> get codes => List.unmodifiable(_codes);

  /// Adds the [sightings] of the frame that the camera took at [pose].
  ///
  /// [drift] is the possible error of the position in [pose]. It becomes larger while the camera sees no known code.
  /// [turnError] is the possible error of the turn, in radians.
  MapUpdate add(
    List<Sighting> sightings, {
    required Pose pose,
    required Lens lens,
    required DateTime at,
    double drift = 0,
    double turnError = 0.01,
  }) {
    final usable = [
      for (final sighting in sightings)
        if (sighting.corners.length == 4 && sighting.size > 0) sighting,
    ];
    final fitted = _locate(usable, pose, lens, drift: drift, turnError: turnError);
    final here = fitted ?? pose;
    final matches = _match(usable, here, limit: fitted == null ? drift : drift.clamp(0, 0.1));
    for (final MapEntry(key: sighting, value: code) in matches.entries) {
      if (_isNear(sighting, code, here)) {
        code._refine(sighting, here, lens);
      } else {
        code._moveTo(_place(sighting, here, _depthOf(here, except: code)));
      }
      code
        ..reads += 1
        ..seenAt = at;
    }
    final added = [
      for (final sighting in usable)
        if (!matches.containsKey(sighting)) _create(sighting, here, at),
    ];
    _mergeCopies();
    return (
      pose: fitted,
      added: [
        for (final code in added)
          if (_codes.contains(code)) code,
      ],
    );
  }

  /// Returns the distance from the camera at [pose] to the codes near the center of its view.
  double distanceFrom(Pose pose) => _depthOf(pose)(const Vec(0, 0, 1));

  /// Removes all the codes.
  void clear() {
    _codes.clear();
    _count = 0;
  }

  PlacedCode _create(Sighting sighting, Pose pose, DateTime at) {
    final code = PlacedCode._(
      number: ++_count,
      key: sighting.key,
      type: sighting.type,
      text: sighting.text,
      corners: _place(sighting, pose, _depthOf(pose)),
      foundAt: at,
    );
    _codes.add(code);
    return code;
  }

  /// Finds the position of the camera with the codes that the map has. Two codes with the same text make more than one
  /// position possible. The function uses the position that agrees with the most codes, and then the nearest one.
  Pose? _locate(List<Sighting> sightings, Pose pose, Lens lens, {required double drift, required double turnError}) {
    ({int count, double move, Vec center})? best;
    for (final sighting in sightings) {
      for (final code in _codes.where((code) => code.key == sighting.key)) {
        final center = centerFor(pose.turn, _pairs(sighting, code));
        if (center == null || seenFrom((turn: pose.turn, center: center), code.center).z <= 0) continue;
        final count = _match(sightings, (turn: pose.turn, center: center), limit: 0).length;
        final move = (center - pose.center).length;
        // One code alone cannot tell a copy of the code from an error of the position. So look at the distance.
        if (count < 2 && move > drift + _ownArea * code.size) continue;
        if (best == null || count > best.count || count == best.count && move < best.move) {
          best = (count: count, move: move, center: center);
        }
      }
    }
    if (best == null) return null;
    final start = (turn: pose.turn, center: best.center);
    final pairs = [
      for (final MapEntry(key: sighting, value: code) in _match(sightings, start, limit: 0).entries)
        ..._pairs(sighting, code),
    ];
    return pairs.isEmpty ? null : fitPose(start, pairs, lens: lens, turnError: turnError) ?? start;
  }

  List<CornerPair> _pairs(Sighting sighting, PlacedCode code) => [
    for (final (i, seen) in sighting.corners.indexed)
      (placed: code.corners[i], seen: seen, weight: sighting.weights[i]),
  ];

  /// Gives each sighting the nearest code with the same text that is at its position. A code gets one sighting only.
  Map<Sighting, PlacedCode> _match(List<Sighting> sightings, Pose pose, {required double limit}) {
    final pairs = [
      for (final sighting in sightings)
        for (final code in _codes)
          if (code.key == sighting.key)
            if (_gap(sighting, code, pose) case final gap when gap < _ownArea * code.size + limit)
              (sighting: sighting, code: code, gap: gap),
    ]..sort((a, b) => a.gap.compareTo(b.gap));
    final matches = <Sighting, PlacedCode>{};
    final used = <PlacedCode>{};
    for (final (:sighting, :code, gap: _) in pairs) {
      if (matches.containsKey(sighting) || used.contains(code)) continue;
      matches[sighting] = code;
      used.add(code);
    }
    return matches;
  }

  bool _isNear(Sighting sighting, PlacedCode code, Pose pose) => _gap(sighting, code, pose) < code.size * 0.35;

  /// Returns the distance between the center of [sighting] and the center of [code], in the units of the map.
  double _gap(Sighting sighting, PlacedCode code, Pose pose) {
    final seen = seenFrom(pose, code.center);
    if (seen.z <= 1e-3) return double.infinity;
    return (sighting.center * seen.z - seen).length;
  }

  List<Vec> _place(Sighting sighting, Pose pose, double Function(Vec) depthOf) => [
    for (final corner in sighting.corners) placedFrom(pose, corner * depthOf(corner)),
  ];

  /// Returns the function that gives the distance of the surface in a direction of the camera at [pose].
  ///
  /// The codes are usually on one surface, for example a panel or a shelf. For a plane, the inverse of the distance is
  /// linear in the direction. The codes near the view have the most effect.
  double Function(Vec) _depthOf(Pose pose, {PlacedCode? except}) {
    final points = [
      for (final code in _codes)
        if (code != except)
          for (final corner in code.corners)
            if (seenFrom(pose, corner) case final seen when seen.z > 1e-3) seen,
    ];
    if (points.isEmpty) return (_) => 1;
    double nearness(Vec point) => 1 / (0.05 + math.pow(point.x / point.z, 2) + math.pow(point.y / point.z, 2));
    final total = points.fold(0.0, (sum, point) => sum + nearness(point));
    final mean = points.fold(0.0, (sum, point) => sum + nearness(point) / point.z) / total;
    final system = LeastSquares(3)
      ..add(const [0, 1, 0], 0, weight: 0.02 * total)
      ..add(const [0, 0, 1], 0, weight: 0.02 * total);
    for (final point in points) {
      system.add([1, point.x / point.z, point.y / point.z], 1 / point.z, weight: nearness(point));
    }
    final plane = system.solve() ?? [mean, 0, 0];
    return (direction) {
      final inverse = plane[0] + plane[1] * direction.x + plane[2] * direction.y;
      return 1 / inverse.clamp(mean / _farthest, mean / _nearest);
    };
  }

  /// Makes one code of two with the same text at the same position. An error of the position can give the two.
  void _mergeCopies() {
    for (var i = 0; i < _codes.length; i++) {
      final code = _codes[i];
      _codes.removeWhere((other) {
        final isCopy =
            other.number > code.number &&
            other.key == code.key &&
            (other.center - code.center).length < 0.5 * math.min(code.size, other.size);
        if (isCopy) code.reads += other.reads;
        return isCopy;
      });
    }
  }
}
