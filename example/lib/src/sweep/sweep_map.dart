import 'dart:math' as math;
import 'dart:ui';

import '../code_type.dart';
import 'lens.dart';
import 'pose_fit.dart';
import 'space.dart';

/// The smallest and the largest distance of a new code, as a part of the distance of the codes near it.
const _nearest = 0.4;
const _farthest = 2.5;

/// The number of earlier views that each new view makes better, and the largest number of views that the map remembers.
const _viewsForEach = 24;
const _maxViews = 120;

/// The smallest movement or turn between two views that the map remembers.
const _viewDistance = 0.08;

/// The expected error of the direction of a corner in a view, in pixels.
const _viewError = 3.0;

/// The force that keeps a corner at its position, if the views do not give a different one.
const _hold = 30.0;

/// Two codes with the same text are different if they are this part of their size away from each other, or more.
const _ownArea = 0.7;

/// The possible error of the position of a code in the view, in pixels. It is important for a code that is far away.
const _viewArea = 12.0;

/// The distance to a known code with the same text, as a part of its size, at which a read is probably that code. The
/// position of the camera can have an error for a short time.
const _nearArea = 1.6;

/// The largest distance between a code and a wrong second entry for it, as a part of its size.
const _twinArea = 3.0;

/// The number of frames that must show one of two entries without the other one, before the map makes one entry of them.
const _twinFrames = 3;

/// A code in the map.
class PlacedCode {
  PlacedCode._({
    required this.number,
    required this.key,
    required this.type,
    required this.text,
    required this._corners,
    required this.foundAt,
  }) : seenAt = foundAt;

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

  /// The numbers of the codes with the same text that one frame had together with this code. Thus they are real copies.
  final Set<int> _copies = {};

  /// The number of frames that had only one of this code and a different one with the same text, although the two were in
  /// the view. The key is the number of the other code.
  final Map<int, int> _alone = {};

  List<Vec> _corners;

  /// The corners in the map: top left, top right, bottom right, bottom left.
  List<Vec> get corners => _corners;

  /// The center in the map.
  Vec get center => Vec.meanOf(_corners);

  /// The length of the longest side.
  double get size => sizeOf(_corners);
}

/// A frame that the map remembers, to find the positions of the codes and of the camera together.
class _View {
  _View(this.pose, this.sightings, this.lens) : _start = pose;

  /// The position of the camera. It becomes better with more views.
  Pose pose;

  /// The first position. Its turn comes from the sensor, so the later ones must have almost the same turn.
  final Pose _start;

  /// The codes in the frame.
  final Map<PlacedCode, Sighting> sightings;

  final Lens lens;

  /// Finds the position of the camera again, from the positions of the codes now.
  void locate() {
    final pairs = [for (final MapEntry(key: code, value: sighting) in sightings.entries) ..._pairs(sighting, code)];
    final next = fitPose((turn: _start.turn, center: pose.center), pairs, lens: lens, steps: 2);
    if (next != null) pose = next;
  }
}

List<CornerPair> _pairs(Sighting sighting, PlacedCode code) => [
  for (final (i, seen) in sighting.corners.indexed) (placed: code.corners[i], seen: seen, weight: sighting.weights[i]),
];

/// The result of one frame: the corrected position of the camera, or `null` if no code was in the map, and the new codes.
typedef MapUpdate = ({Pose? pose, List<PlacedCode> added});

/// The positions of all the codes of a sweep.
///
/// The unit of length is the distance to the first code. The map does not know the real size of a code.
class SweepMap {
  final List<PlacedCode> _codes = [];
  final List<_View> _views = [];
  int _count = 0;
  int _nextView = 0;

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
    final matches = _match(usable, here, lens, limit: fitted == null ? drift : drift.clamp(0, 0.1), area: _nearArea);
    for (final MapEntry(key: sighting, value: code) in matches.entries) {
      if (!_isNear(sighting, code, here)) _move(code, _place(sighting, here, _depthOf(here, except: code)));
      code
        ..reads += 1
        ..seenAt = at;
    }
    final added = {
      for (final sighting in usable)
        if (!matches.containsKey(sighting)) _create(sighting, here, at): sighting,
    };
    final view = _View(here, {
      for (final MapEntry(key: sighting, value: code) in matches.entries) code: sighting,
      ...added,
    }, lens);
    if (usable.isNotEmpty) _improve(view);
    _noteCopies(view);
    _mergeCopies();
    return (pose: fitted == null ? null : view.pose, added: added.keys.where(_codes.contains).toList());
  }

  /// Returns the distance from the camera at [pose] to the codes near the center of its view.
  double distanceFrom(Pose pose) => _depthOf(pose)(const Vec(0, 0, 1));

  /// Removes all the codes.
  void clear() {
    _codes.clear();
    _views.clear();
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
        final count = _match(sightings, (turn: pose.turn, center: center), lens, limit: 0).length;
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
      for (final MapEntry(key: sighting, value: code) in _match(sightings, start, lens, limit: 0).entries)
        ..._pairs(sighting, code),
    ];
    return pairs.isEmpty ? null : fitPose(start, pairs, lens: lens, turnError: turnError) ?? start;
  }

  /// Gives each sighting the nearest code with the same text that is at its position. A code gets one sighting only.
  ///
  /// The largest distance is the part [area] of the size of the code, and [limit].
  Map<Sighting, PlacedCode> _match(
    List<Sighting> sightings,
    Pose pose,
    Lens lens, {
    required double limit,
    double area = _ownArea,
  }) {
    double farthest(PlacedCode code) =>
        area * code.size + limit + lens.pixel * _viewArea * seenFrom(pose, code.center).z;
    final pairs = [
      for (final sighting in sightings)
        for (final code in _codes)
          if (code.key == sighting.key)
            if (_gap(sighting, code, pose) case final gap when gap < farthest(code))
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

  /// Makes the positions of the codes and of the camera better, with [view] and some of the earlier views.
  ///
  /// The function finds the camera from the codes, and then the codes from the camera. Each call does this for a part of
  /// the views only, so that the time stays short. The errors become smaller with each frame.
  void _improve(_View view) {
    final some = [
      view,
      for (var i = 0; i < math.min(_views.length, _viewsForEach); i++) _views[(_nextView + i) % _views.length],
    ];
    _nextView += _viewsForEach;
    for (final view in some) {
      view.locate();
    }
    final views = [view, ..._views];
    for (final code in {for (final view in some) ...view.sightings.keys}) {
      _placeAgain(code, views);
    }
    view.locate();
    if (_isUseful(view)) _views.add(view);
    if (_views.length > _maxViews) {
      // Remove each second one of the older views.
      final half = _views.length ~/ 2;
      _views.replaceRange(0, half, [for (var i = 0; i < half; i += 2) _views[i]]);
    }
  }

  /// A view is useful if it is from a different position than the last one, or if it has other codes.
  bool _isUseful(_View view) {
    final last = _views.lastOrNull;
    if (last == null || view.sightings.keys.any((code) => !last.sightings.containsKey(code))) return true;
    final move = (view.pose.center - last.pose.center).length / distanceFrom(view.pose);
    return move + view.pose.turn.after(last.pose.turn.inverse).angle > _viewDistance;
  }

  /// Puts each corner of [code] at the point where the lines from all the [views] meet.
  void _placeAgain(PlacedCode code, List<_View> views) {
    final systems = [
      for (final corner in code.corners)
        LeastSquares(3)
          ..add(const [1, 0, 0], corner.x, weight: _hold)
          ..add(const [0, 1, 0], corner.y, weight: _hold)
          ..add(const [0, 0, 1], corner.z, weight: _hold),
    ];
    for (final view in views) {
      final sighting = view.sightings[code];
      if (sighting == null) continue;
      final (back, center) = (view.pose.turn.inverse, view.pose.center);
      for (final (i, seen) in sighting.corners.indexed) {
        final point = seenFrom(view.pose, code.corners[i]);
        if (point.z <= 1e-3) continue;
        final deviation = view.lens.pixel * _viewError * point.z;
        final gap = (seen * point.z - point).length / deviation;
        final weight = sighting.weights[i] / (deviation * deviation) * (gap < 2 ? 1 : 2 / gap);
        // One line across the view, and one line down.
        final across = back.apply(Vec(1, 0, -seen.x));
        final down = back.apply(Vec(0, 1, -seen.y));
        systems[i]
          ..add([across.x, across.y, across.z], across.dot(center), weight: weight)
          ..add([down.x, down.y, down.z], down.dot(center), weight: weight);
      }
    }
    final corners = [
      for (final system in systems)
        if (system.solve() case final point?) Vec(point[0], point[1], point[2]),
    ];
    if (corners.length == code.corners.length) code._corners = corners;
  }

  /// Puts [code] at a new position. The earlier views had it at a wrong one, so they do not count.
  void _move(PlacedCode code, List<Vec> corners) {
    code._corners = corners;
    for (final view in _views) {
      view.sightings.remove(code);
    }
  }

  /// Remembers which codes with the same text are in [view] together, and which are not, although they had to be.
  void _noteCopies(_View view) {
    bool isInView(PlacedCode code) => code.corners.every((corner) {
      final seen = seenFrom(view.pose, corner);
      return seen.z > 1e-3 && (Offset.zero & view.lens.uprightSize).contains(view.lens.uprightOf(seen));
    });
    for (final code in view.sightings.keys) {
      for (final other in _codes) {
        if (other == code || other.key != code.key) continue;
        if (view.sightings.containsKey(other)) {
          code._copies.add(other.number);
        } else if (isInView(other)) {
          for (final (one, two) in [(code, other), (other, code)]) {
            one._alone[two.number] = (one._alone[two.number] ?? 0) + 1;
          }
        }
      }
    }
  }

  /// Makes one code of two with the same text, if an error of the position gave the two.
  ///
  /// The decoder reads two real codes in the view together at some time. It never reads a wrong second entry together with
  /// the first one.
  void _mergeCopies() {
    for (var i = 0; i < _codes.length; i++) {
      final code = _codes[i];
      _codes.removeWhere((other) {
        if (other.number <= code.number || other.key != code.key) return false;
        final isTwin = !code._copies.contains(other.number) && (code._alone[other.number] ?? 0) >= _twinFrames;
        final limit = (isTwin ? _twinArea : 0.5) * math.min(code.size, other.size);
        final isSame = (other.center - code.center).length < limit;
        if (isSame) _merge(code, other);
        return isSame;
      });
    }
  }

  /// Moves the reads of [other] to [code]. The newer position is the better one, because the camera is there now.
  void _merge(PlacedCode code, PlacedCode other) {
    _move(code, other.corners);
    for (final view in _views) {
      if (view.sightings.remove(other) case final sighting?) view.sightings[code] = sighting;
    }
    code
      ..reads += other.reads
      .._copies.addAll(other._copies);
    if (other.seenAt.isAfter(code.seenAt)) code.seenAt = other.seenAt;
  }
}
