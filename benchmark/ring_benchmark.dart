// The output of a benchmark goes to the terminal.
// ignore_for_file: avoid_print
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:pure_qr/pure_qr.dart';
import 'package:pure_qr/ring_code.dart';

import 'ring/scene.dart';

/// The text of the two codes. The primer of the Ring Code does not have the name of this site.
const _url = 'https://www.kunsthalle-bremen.de/en/view/exhibitions/exb-page/sunken-harbour?slot=1430';

/// A text with the same length that no code can make shorter. The option `--text=random` selects it.
const _random = 'qZ7~vX2#kP9!mW4_rT6*yB1^cN8-hJ3+gF5=dS0&aL.uE%xQ(oV)iK|wR<zM>tY{pH}bG[nC]eU;fA@lD?sO:jI';

/// The number of photos for each level of each condition. The option `--photos=100` changes it.
const _defaultPhotos = 24;

typedef _SceneOf = Scene Function(double level, math.Random random);

/// The conditions, with the levels from easy to hard.
final Map<String, (List<double>, _SceneOf)> _conditions = {
  'side in pixels': ([140, 110, 90, 75, 65, 55], (level, random) => Scene(side: level, turn: _any(random))),
  'blur (sigma)': ([2, 3, 4, 5, 6], (level, random) => Scene(blur: level, turn: _any(random))),
  'noise (sigma)': ([30, 50, 70, 90, 110], (level, random) => Scene(noise: level, turn: _any(random))),
  'tilt (degrees)': ([30, 45, 55, 65, 72], (level, random) => Scene(tilt: level, turn: _any(random), noise: 6)),
  'bend (degrees)': (
    [30, 60, 90, 120, 150],
    (level, random) => Scene(side: 320, curve: level, tilt: 25, turn: _any(random), noise: 6),
  ),
  'white sticker (% of side)': ([20, 30, 40, 50, 60], (level, random) => _sticker(level, random, 1)),
  'black sticker (% of side)': ([20, 30, 40, 50, 60], (level, random) => _sticker(level, random, 0)),
  'corner missing (% of side)': ([10, 20, 30, 40, 50], _corner),
  'scratches (number)': ([1, 2, 3, 5, 8], _scratches),
  'dirt (% of area)': ([4, 8, 12, 16, 20], _dirt),
  'black surroundings, no border': (
    [240, 120],
    (level, random) => Scene(side: level, paper: 20, turn: _any(random), noise: 6),
  ),
  'phone photo: all, small': (
    [1, 2, 3, 4],
    (level, random) => Scene(
      side: 200,
      blur: 0.6 * level,
      noise: 6 * level,
      tilt: 12 * level,
      shadow: 0.18 * level,
      turn: _any(random),
      damage: _sticker(8 * level, random, random.nextInt(2).toDouble()).damage,
    ),
  ),
};

double _any(math.Random random) => random.nextDouble() * 360;

/// A round sticker at a position on the paper.
Scene _sticker(double level, math.Random random, double light) {
  final radius = level / 200;
  final (x, y) = (random.nextDouble(), random.nextDouble());
  return Scene(
    turn: _any(random),
    noise: 6,
    damage: (u, v) => (u - x) * (u - x) + (v - y) * (v - y) < radius * radius ? light : null,
  );
}

Scene _corner(double level, math.Random random) {
  final (right, below) = (random.nextBool(), random.nextBool());
  return Scene(
    turn: _any(random),
    noise: 6,
    damage: (u, v) => (right ? 1 - u : u) + (below ? 1 - v : v) < level / 100 ? 1 : null,
  );
}

/// White lines from one side of the paper to the other. Each has a width of 1.5% of the paper.
Scene _scratches(double level, math.Random random) {
  final lines = [
    for (var i = 0; i < level; i++) (angle: random.nextDouble() * math.pi, offset: (random.nextDouble() - 0.5) * 0.8),
  ];
  bool isOn(({double angle, double offset}) line, double u, double v) =>
      ((u - 0.5) * math.cos(line.angle) + (v - 0.5) * math.sin(line.angle) - line.offset).abs() < 0.0075;
  return Scene(turn: _any(random), noise: 6, damage: (u, v) => lines.any((line) => isOn(line, u, v)) ? 1 : null);
}

/// Small dark and light spots, with a radius of 2% of the paper.
Scene _dirt(double level, math.Random random) {
  final spots = [
    for (var i = 0; i < level / 100 / (math.pi * 0.0004); i++)
      (x: random.nextDouble(), y: random.nextDouble(), light: random.nextInt(2).toDouble()),
  ];
  double? lightAt(double u, double v) =>
      spots.where((spot) => (u - spot.x) * (u - spot.x) + (v - spot.y) * (v - spot.y) < 0.0004).firstOrNull?.light;
  return Scene(turn: _any(random), noise: 6, damage: lightAt);
}

typedef _Score = ({int read, int wrong, int microseconds});

/// Compares the codes with the same text, on the same area of paper with the quiet zone.
///
/// The arguments are parts of the names of conditions. The option `--ecc=high` selects the error correction.
Future<void> main(List<String> args) async {
  final names = args.where((arg) => !arg.startsWith('--')).toList();
  final photos = int.parse(_option(args, 'photos') ?? '$_defaultPhotos');
  final ecc = ErrorCorrection.values.byName(_option(args, 'ecc') ?? 'medium');
  final text = _option(args, 'text') == 'random' ? _random : _url;
  final work = [
    for (final name in _conditions.keys)
      if (names.isEmpty || names.any(name.contains))
        for (final level in _conditions[name]?.$1 ?? const <double>[]) (name: name, level: level),
  ];
  final scores = [for (final _ in work) <List<_Score>>[]];
  final queue = [
    for (var photo = 0; photo < photos; photo += _photosPerIsolate)
      for (var i = 0; i < work.length; i++) (index: i, first: photo, last: math.min(photos, photo + _photosPerIsolate)),
  ].iterator;
  Future<void> run() async {
    while (queue.moveNext()) {
      final (:index, :first, :last) = queue.current;
      final (:name, :level) = work[index];
      scores[index].add(await Isolate.run(() => _score(name, level, photos: (first, last), ecc: ecc, text: text)));
    }
  }

  await Future.wait([for (var i = 0; i < math.max(1, Platform.numberOfProcessors ~/ 2); i++) run()]);
  _report(work, scores.map(_sumOf).toList(), photos: photos);
}

/// The number of photos that one isolate examines. More isolates can then work at the same time.
const _photosPerIsolate = 3;

List<_Score> _sumOf(List<List<_Score>> parts) => parts.reduce(
  (a, b) => [
    for (final (i, score) in a.indexed)
      (
        read: score.read + b[i].read,
        wrong: score.wrong + b[i].wrong,
        microseconds: score.microseconds + b[i].microseconds,
      ),
  ],
);

String? _option(List<String> args, String name) =>
    args.where((arg) => arg.startsWith('--$name=')).firstOrNull?.split('=').last;

List<_Score> _score(
  String name,
  double level, {
  required (int, int) photos,
  required ErrorCorrection ecc,
  required String text,
}) {
  final qr = encodeQR(
    text: text,
    opts: QrOpts(ecc: ecc),
  ).valueOrNull?.toBitmap(border: 4);
  final ring = encodeRing(
    text: text,
    opts: RingOpts(ecc: ecc),
  ).valueOrNull?.toBitmap();
  final sceneOf = _conditions[name]?.$2;
  if (qr == null || ring == null || sceneOf == null) throw StateError('No code for $name');
  return [
    _measure(qr, sceneOf, level, photos, expected: text, (image) {
      final codes = QrDecoder.decode(image, options: const QrDecodeOptions(stopAtFirst: true)).valueOrNull;
      return codes?.firstOrNull?.text;
    }),
    _measure(ring, sceneOf, level, photos, expected: text, (image) {
      return RingDecoder.decode(image, stopAtFirst: true).valueOrNull?.firstOrNull?.text;
    }),
  ];
}

_Score _measure(
  Bitmap code,
  _SceneOf sceneOf,
  double level,
  (int, int) photos,
  String? Function(QrImage) decode, {
  required String expected,
}) {
  var (read, wrong) = (0, 0);
  // The first decode of an isolate makes the tables. Do not measure it.
  decode(const Scene().photograph(code, math.Random(0)));
  final watch = Stopwatch();
  for (var photo = photos.$1; photo < photos.$2; photo++) {
    // The two codes get the same scenes.
    final random = math.Random(photo * 7919 + 1);
    final image = sceneOf(level, random).photograph(code, random);
    watch.start();
    final text = decode(image);
    watch.stop();
    if (text == expected) read++;
    if (text != null && text != expected) wrong++;
  }
  return (read: read, wrong: wrong, microseconds: watch.elapsedMicroseconds);
}

void _report(List<({String name, double level})> work, List<List<_Score>> scores, {required int photos}) {
  String percent(int read) => '${(100 * read / photos).round()}%'.padLeft(5);
  String time(int microseconds) => (microseconds / 1000 / photos).toStringAsFixed(1).padLeft(7);
  print('${'condition'.padRight(32)}level     QR   Ring    ms QR  ms Ring');
  var (qrTotal, ringTotal, wrong) = (0, 0, 0);
  for (final (index, (:name, :level)) in work.indexed) {
    final [qr, ring] = scores[index];
    qrTotal += qr.read;
    ringTotal += ring.read;
    wrong += qr.wrong + ring.wrong;
    print(
      '${name.padRight(32)}${level.toStringAsFixed(0).padLeft(5)}  ${percent(qr.read)}  ${percent(ring.read)}'
      '  ${time(qr.microseconds)}  ${time(ring.microseconds)}',
    );
  }
  print('photos: ${work.length * photos}, read QR: $qrTotal, read Ring: $ringTotal, wrong texts: $wrong');
}
