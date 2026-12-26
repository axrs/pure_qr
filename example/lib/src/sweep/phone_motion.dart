import 'package:flutter/services.dart';

import 'lens.dart';
import 'space.dart';

const _turns = EventChannel('pure_qr_example/turn');
const _lens = MethodChannel('pure_qr_example/lens');

/// The smallest and the largest focal length that is possible for the main camera of a phone.
const _smallestFocal = 0.4;
const _largestFocal = 2.0;

/// The turn of the phone at one time.
typedef PhoneTurn = ({DateTime at, Turn turn});

/// The turns of the phone, from its gyroscope. The stream is empty on a phone with no gyroscope.
Stream<PhoneTurn> phoneTurns() => _turns
    .receiveBroadcastStream()
    .map((event) => event is List<double> && event.length == 5 ? turnOfRead(event) : null)
    .where((turn) => turn != null)
    .cast<PhoneTurn>();

/// Returns the turn for one read of the sensor: the time in microseconds, and the x, y, z and w of the quaternion.
///
/// The sensor gives the turn from the phone to the world, with y up and z out of the screen. The camera looks to the
/// other side, with y down.
PhoneTurn turnOfRead(List<double> read) {
  const flip = Turn(Vec(1, 0, 0), Vec(0, -1, 0), Vec(0, 0, -1));
  return (
    at: DateTime.fromMicrosecondsSinceEpoch(read[0].toInt()),
    turn: flip.after(Turn.ofQuaternion(read[1], read[2], read[3], read[4]).inverse),
  );
}

/// Returns the focal length of the back camera as a part of the long side of a frame.
Future<double> focalOfCamera() async {
  try {
    final focal = await _lens.invokeMethod<double>('focal');
    return focal != null && focal > _smallestFocal && focal < _largestFocal ? focal : defaultFocal;
  } on PlatformException {
    return defaultFocal;
  } on MissingPluginException {
    return defaultFocal;
  }
}
