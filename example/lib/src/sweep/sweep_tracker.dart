import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../found_code.dart';
import '../frame.dart';
import 'lens.dart';
import 'motion.dart';
import 'space.dart';
import 'sweep_map.dart';

/// The number of frames that the tracker remembers. A decode must end before the app forgets its frame.
const _maxFrames = 120;

/// The number of reads of the sensor that the tracker remembers.
const _maxTurns = 400;

/// The time from the exposure of a frame to its arrival in the app. The camera does not tell it, so this is an estimate.
const frameDelay = Duration(milliseconds: 50);

/// The growth of the possible error of the position in one second, if the pictures show the movement and if they do not.
const _slowDrift = 0.04;
const _fastDrift = 0.4;

/// The possible error of the position immediately after the camera saw a known code.
const _smallDrift = 0.02;

/// The possible error at which the boxes are probably at wrong positions.
const _lostDrift = 0.35;

/// The possible error of the turn, in radians, with a sensor and without one.
const _sensorTurnError = 0.01;
const _guessedTurnError = 0.3;

/// The speed at which a frame usually has too much blur for the decoder, in radians for each second.
const _fastSpeed = 0.8;

class _TrackedFrame {
  _TrackedFrame({required this.at, required this.sensor, required this.center, required this.picture});

  final DateTime at;
  final Turn sensor;
  final SmallPicture picture;
  Vec center;
}

/// Follows the camera while a person moves it over many codes, and keeps the position of each code.
///
/// Three sources give the position of the camera:
///
/// - The sensor of the phone gives the turn. It cannot give a movement to the side.
/// - The change of the picture between two frames gives the movement. Its small errors add up.
/// - Each code that the map has corrects the two others.
class SweepTracker extends ChangeNotifier {
  /// The codes with their positions.
  final SweepMap map = SweepMap();

  final List<({DateTime at, Turn turn})> _turns = [];
  final List<_TrackedFrame> _frames = [];
  Turn _correction = Turn.none;
  Vec _lastMovement = Vec.zero;
  double _drift = 0;
  double _speed = 0;

  /// The lens of the camera, or `null` before the first frame.
  Lens? get lens => _lens;
  Lens? _lens;

  /// If `true`, the phone has a sensor that gives its turn.
  bool get hasSensor => _turns.isNotEmpty;

  /// If `true`, the boxes are probably at wrong positions. The camera must see a known code to correct them.
  bool get isLost => map.codes.isNotEmpty && _drift > _lostDrift;

  /// If `true`, the phone moves so fast that the decoder probably misses codes.
  bool get isTooFast => _speed > _fastSpeed;

  /// The position of the camera in the last frame, or `null` before the first frame.
  Pose? get pose => _frames.isEmpty ? null : _poseOf(_frames.last);

  /// Adds a read of the sensor: the turn from the map to the camera at the time [at].
  void addTurn(Turn turn, {required DateTime at}) {
    _turns.add((at: at, turn: turn));
    if (_turns.length > _maxTurns) _turns.removeRange(0, _maxTurns ~/ 4);
  }

  /// Adds a camera frame that arrived at the time [at]. Call this for each frame, also if the app does not decode it.
  void addFrame(LumaFrame frame, {required Lens lens, required DateTime at}) {
    _lens = lens;
    final last = _frames.lastOrNull;
    final next = _TrackedFrame(
      at: at,
      sensor: _turnAt(at.subtract(frameDelay)) ?? last?.sensor ?? Turn.none,
      center: last?.center ?? Vec.zero,
      picture: SmallPicture.of(frame),
    );
    if (last != null) _follow(last, next, lens);
    _frames.add(next);
    if (_frames.length > _maxFrames) _frames.removeAt(0);
    notifyListeners();
  }

  /// Adds the codes that the decoder [found] in the frame that arrived at the time [at]. Returns the new codes.
  List<PlacedCode> addFound(List<FoundCode> found, {required DateTime at}) {
    final (index, lens) = (_frames.indexWhere((frame) => frame.at == at), _lens);
    if (index < 0 || lens == null || found.isEmpty) return const [];
    final frame = _frames[index];
    final before = _poseOf(frame);
    final (:pose, :added) = map.add(
      [for (final code in found) lens.sightingOf(code)],
      pose: before,
      lens: lens,
      at: at,
      drift: _drift,
      turnError: hasSensor ? _sensorTurnError : _guessedTurnError,
    );
    if (pose != null) {
      _correction = frame.sensor.inverse.after(pose.turn);
      final shift = pose.center - before.center;
      for (final later in _frames.skip(index)) {
        later.center += shift;
      }
    }
    if (pose != null || added.isNotEmpty) _drift = _smallDrift;
    notifyListeners();
    return added;
  }

  /// Removes all the codes, and starts a new map at the position of the camera.
  void clear() {
    map.clear();
    _frames.clear();
    _correction = Turn.none;
    _lastMovement = Vec.zero;
    _drift = 0;
    _speed = 0;
    notifyListeners();
  }

  Pose _poseOf(_TrackedFrame frame) => (turn: frame.sensor.after(_correction), center: frame.center);

  /// Moves [next] by the movement that the pictures show.
  void _follow(_TrackedFrame last, _TrackedFrame next, Lens lens) {
    final turn = next.sensor.after(last.sensor.inverse);
    final distance = map.distanceFrom(_poseOf(last));
    final seen = movementBetween(last.picture, next.picture, turn: turn, lens: lens, distance: distance);
    // If the pictures do not show the movement, the phone probably continues, and then stops.
    final movement = seen ?? _lastMovement * 0.85;
    _lastMovement = movement;
    next.center += _poseOf(next).turn.inverse.apply(movement);
    final seconds = next.at.difference(last.at).inMicroseconds / Duration.microsecondsPerSecond;
    _drift = math.min(_drift + seconds * (seen == null ? _fastDrift : _slowDrift), 3);
    // The mean of the last frames, so that the hint does not flicker.
    if (seconds > 0) _speed += ((turn.angle + movement.length / distance) / seconds - _speed) * 0.2;
  }

  /// Returns the read of the sensor that is nearest to [at], or `null` if there is none.
  Turn? _turnAt(DateTime at) {
    if (_turns.isEmpty) return null;
    var best = _turns.last;
    for (final read in _turns.reversed) {
      if (read.at.difference(at).abs() > best.at.difference(at).abs()) break;
      best = read;
    }
    return best.turn;
  }
}
