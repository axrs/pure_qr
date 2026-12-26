/// Counts the simulated photos that the reader reads, for each size of the line.
///
/// Run it with `dart run tool/photo_benchmark.dart photos 3` for different photos, or with `paper 3` for different
/// printers. The number is the number of photos of each kind.
library;

import 'dart:isolate';
import 'dart:math';

import 'package:groove/groove.dart';

import '../test/photo.dart';

const _shots = <String, Shot>{
  'good': goodShot,
  'disc 700 px': (diameter: 700, tilt: 0.2, blur: 0.8, noise: 4, lens: 0, curl: 0, dirt: 0, offset: 0),
  'disc 2000 px': (diameter: 2000, tilt: 0.3, blur: 2, noise: 5, lens: 0, curl: 0, dirt: 0, offset: 0.1),
  'tilt 40': (diameter: 1000, tilt: 0.7, blur: 1, noise: 4, lens: 0, curl: 0, dirt: 0, offset: 0),
  'blur 1.6': (diameter: 1000, tilt: 0.2, blur: 1.6, noise: 4, lens: 0, curl: 0, dirt: 0, offset: 0),
  'noise 12': (diameter: 1000, tilt: 0.3, blur: 1, noise: 12, lens: 0, curl: 0, dirt: 0, offset: 0),
  'lens': (diameter: 1000, tilt: 0.3, blur: 1, noise: 4, lens: 0.02, curl: 0, dirt: 0, offset: 0),
  'curl 0.15': (diameter: 1000, tilt: 0.2, blur: 1, noise: 4, lens: 0, curl: 0.15, dirt: 0, offset: 0),
  'curl 0.3': (diameter: 1000, tilt: 0.2, blur: 1, noise: 4, lens: 0, curl: 0.3, dirt: 0, offset: 0),
  'dirt': (diameter: 1000, tilt: 0.2, blur: 1, noise: 4, lens: 0, curl: 0, dirt: 0.22, offset: 0),
};

/// The width of the disc in millimeters, the dots of the printer, and how far the ink flows in millimeters.
final _prints = [
  for (final width in [100.0, 150.0])
    for (final (dpi, spread) in [(600, 0.01), (600, 0.03), (600, 0.05), (300, 0.03), (300, 0.05)]) (width, dpi, spread),
];

/// A photo from a hand, of paper that is not fully flat.
const Shot _handShot = (diameter: 1300, tilt: 0.25, blur: 1.3, noise: 5, lens: 0.01, curl: 0.1, dirt: 0, offset: 0);

Future<void> main(List<String> arguments) async {
  final photos = arguments.length < 2 ? 3 : int.parse(arguments[1]);
  final jobs = [
    if (arguments.firstOrNull == 'paper')
      for (final (width, dpi, spread) in _prints)
        for (final size in GrooveSize.values)
          (
            '${width.round()} mm, $dpi dpi, ink $spread mm',
            size,
            _handShot,
            (GrooveDisc disc, int seed) => printDisc(disc, width: width, dpi: dpi, spread: spread, seed: seed),
          )
    else
      for (final MapEntry(key: name, value: shot) in _shots.entries)
        for (final size in GrooveSize.values)
          (name, size, shot, (GrooveDisc disc, int seed) => printDisc(disc, seed: seed)),
  ];
  var next = 0;
  Future<void> work() async {
    while (next < jobs.length) {
      final (name, size, shot, toInk) = jobs[next++];
      print(await Isolate.run(() => _measure(name, size, shot, toInk, photos)));
    }
  }

  await Future.wait([for (var i = 0; i < 10; i++) work()]);
}

String _measure(String name, GrooveSize size, Shot shot, Ink Function(GrooveDisc disc, int seed) toInk, int photos) {
  final watch = Stopwatch();
  var correct = 0;
  var note = '';
  for (var seed = 1; seed <= photos; seed++) {
    final random = Random(seed);
    final text = String.fromCharCodes([for (var i = 0; i < size.capacity - 1; i++) 32 + random.nextInt(95)]);
    final photo = takePhoto(toInk(GrooveDisc.encode(TextMessage(text), size)!, seed), shot, seed);
    watch.start();
    final reading = readGroove(photo);
    watch.stop();
    switch (reading) {
      case GrooveRead(:final TextMessage message, :final error):
        note = 'error ${error.toStringAsFixed(2)}';
        if (message.text == text) correct++;
      case GrooveUnclear(size: final seen, :final pixels):
        note = 'unclear ${seen?.label} ${pixels.round()} px';
      default:
        note = '${reading.runtimeType}';
    }
  }
  final time = watch.elapsedMilliseconds ~/ photos;
  return '${name.padRight(28)} ${size.label.padRight(11)} ${'${size.capacity}'.padLeft(6)}  $correct/$photos  $time ms  $note';
}
