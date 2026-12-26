// The output of a benchmark goes to the terminal.
// ignore_for_file: avoid_print
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:pure_codes/pure_codes.dart';

import 'scene.dart';

/// The codes, for example the number of a parcel and the number of a product.
const Map<String, (String, BarcodeFormat)> _barcodes = {
  'Code 128': ('1Z999AA10123456784', .code128),
  'EAN-13': ('4006381333931', .ean13),
  'Code 39': ('PART-4711', .code39),
  'Code 93': ('Part 4711/b', .code93),
  'ITF-14': ('15400141288763', .itf14),
  'Codabar': ('A40156B', .codabar),
  'DataBar': ('20012345678909', .dataBar),
  'DataBarStk': ('20012345678909', .dataBarStacked),
  'DataBarExpStk': ('01900123456789083103001750', .dataBarExpandedStacked),
  'Pharma': ('123456', .pharmacode),
  'DataBarExp': ('01900123456789083103001750', .dataBarExpanded),
};

/// The number of the Pharmacode from the other side. A photo at any angle does not show which side is correct.
const _turnedPharma = '98886';

final _allCodes = [..._barcodes.keys, 'PDF417'];

/// The text of a boarding pass.
const _pass = 'M1DESMARAIS/LUC       EABC123 YULFRAAC 0834 326J001A0025 100';

/// A code: its text, its label, and the function that reads it.
typedef _Code = ({String text, Bitmap? label, Iterable<ScannedCode> Function(CodeImage image) decode});

_Code _codeOf(String name) {
  if (_barcodes[name] case (final text, final format)?) {
    final symbol = encodeBarcode(text: text, format: format).valueOrNull;
    return (
      text: text,
      label: symbol == null ? null : labelOf(symbol),
      decode: (image) =>
          BarcodeDecoder.decode(
            image,
            formats: format == .pharmacode ? {format} : null,
          ).valueOrNull ??
          const [],
    );
  }
  final code = encodePdf417(text: _pass).valueOrNull?.toBitmap();
  return (
    text: _pass,
    label: code == null ? null : squareLabelOf(code),
    decode: (image) => Pdf417Decoder.decode(image).valueOrNull ?? const [],
  );
}

typedef _SceneOf = Scene Function(double level, double modules, math.Random random);

/// The conditions, with the levels from easy to hard. The size of a module is 3 pixels, if the condition does not
/// change it.
final Map<String, (List<double>, _SceneOf)> _conditions = {
  'pixels for each module': ([3, 2, 1.5, 1.25, 1], (level, n, r) => Scene(side: level * n, turn: _any(r), noise: 3)),
  'blur (sigma in modules)': (
    [0.4, 0.6, 0.8, 1, 1.2],
    (level, n, r) => Scene(side: 3 * n, blur: 3 * level, turn: _any(r), noise: 3),
  ),
  'noise (sigma)': ([10, 20, 30, 45, 60], (level, n, r) => Scene(side: 3 * n, noise: level, turn: _any(r))),
  'tilt (degrees)': ([30, 45, 55, 65, 72], (level, n, r) => Scene(side: 3 * n, tilt: level, turn: _any(r), noise: 6)),
  'bend (degrees)': (
    [30, 60, 90, 120, 150],
    (level, n, r) => Scene(side: 3 * n, curve: level, tilt: 25, turn: _any(r), noise: 6),
  ),
  'sticker (% of width)': ([10, 20, 30, 40, 50], _sticker),
  'scratches (number)': ([1, 2, 4, 8, 12], _scratches),
  'phone photo: all, small': (
    [1, 2, 3, 4],
    (level, n, r) => Scene(
      side: 2.5 * n,
      blur: 0.4 * level,
      noise: 5 * level,
      tilt: 12 * level,
      shadow: 0.18 * level,
      turn: _any(r),
      damage: _sticker(5 * level, n, r).damage,
    ),
  ),
};

double _any(math.Random random) => random.nextDouble() * 360;

/// A round white or black sticker on the bars.
Scene _sticker(double level, double modules, math.Random random) {
  final radius = level / 200;
  final (x, y) = (random.nextDouble(), 0.5 + (random.nextDouble() - 0.5) * kBarHeight);
  final light = random.nextInt(2).toDouble();
  return Scene(
    side: 3 * modules,
    turn: _any(random),
    noise: 6,
    damage: (u, v) => (u - x) * (u - x) + (v - y) * (v - y) < radius * radius ? light : null,
  );
}

/// White lines with a width of 1% of the paper.
Scene _scratches(double level, double modules, math.Random random) {
  final lines = [
    for (var i = 0; i < level; i++)
      (angle: random.nextDouble() * math.pi, offset: (random.nextDouble() - 0.5) * kBarHeight),
  ];
  bool isOn(({double angle, double offset}) line, double u, double v) =>
      ((u - 0.5) * math.cos(line.angle) + (v - 0.5) * math.sin(line.angle) - line.offset).abs() < 0.005;
  return Scene(
    side: 3 * modules,
    turn: _any(random),
    noise: 6,
    damage: (u, v) => lines.any((line) => isOn(line, u, v)) ? 1 : null,
  );
}

typedef _Score = ({int read, int wrong, int microseconds});

/// Counts the codes that `BarcodeDecoder` and `Pdf417Decoder` read in simulated photos.
///
/// The arguments are parts of the names of conditions. The option `--photos=50` changes the number of photos, and
/// `--codes=EAN-13,PDF417` selects the codes.
Future<void> main(List<String> args) async {
  final names = args.where((arg) => !arg.startsWith('--')).toList();
  final option = args.where((arg) => arg.startsWith('--photos=')).firstOrNull;
  final photos = int.parse(option?.split('=').last ?? '12');
  final codes = args.where((arg) => arg.startsWith('--codes=')).firstOrNull?.split('=').last.split(',') ?? _allCodes;
  final work = [
    for (final MapEntry(key: name, value: (levels, _)) in _conditions.entries)
      if (names.isEmpty || names.any(name.contains))
        for (final level in levels)
          for (final code in codes) (name: name, level: level, code: code),
  ];
  final scores = List<_Score>.filled(work.length, (read: 0, wrong: 0, microseconds: 0));
  final queue = Iterable<int>.generate(work.length).iterator;
  Future<void> run() async {
    while (queue.moveNext()) {
      final i = queue.current;
      final (:name, :level, :code) = work[i];
      scores[i] = await Isolate.run(() => _score(name, level, code: code, photos: photos));
    }
  }

  await Future.wait([for (var i = 0; i < math.max(1, Platform.numberOfProcessors ~/ 2); i++) run()]);
  _report(work, scores, codes: codes, photos: photos);
}

_Score _score(String name, double level, {required String code, required int photos}) {
  final (:text, :label, :decode) = _codeOf(code);
  final sceneOf = _conditions[name]?.$2;
  if (label == null || sceneOf == null) throw StateError('No code for $name');
  var (read, wrong) = (0, 0);
  final watch = Stopwatch();
  for (var photo = 0; photo < photos; photo++) {
    final random = math.Random(photo * 7919 + 1);
    final image = sceneOf(level, label.width.toDouble(), random).photograph(label, random);
    watch.start();
    final results = decode(image).toList();
    watch.stop();
    bool isCorrect(ScannedCode result) => result.text == text || (code == 'Pharma' && result.text == _turnedPharma);
    if (results.any(isCorrect)) read++;
    wrong += results.where((result) => !isCorrect(result)).length;
  }
  return (read: read, wrong: wrong, microseconds: watch.elapsedMicroseconds);
}

void _report(
  List<({String name, double level, String code})> work,
  List<_Score> scores, {
  required List<String> codes,
  required int photos,
}) {
  print('${'condition'.padRight(28)}level  ${codes.map((code) => '${code.padLeft(9)}      ms').join()}');
  for (var i = 0; i < work.length; i += codes.length) {
    final cells = [
      for (final (:read, wrong: _, :microseconds) in scores.skip(i).take(codes.length))
        '${'${(100 * read / photos).round()}%'.padLeft(9)}${(microseconds / 1000 / photos).toStringAsFixed(1).padLeft(8)}',
    ];
    print('${work[i].name.padRight(28)}${'${work[i].level}'.padLeft(5)}  ${cells.join()}');
  }
  final read = scores.fold(0, (sum, score) => sum + score.read);
  final wrong = scores.fold(0, (sum, score) => sum + score.wrong);
  print('photos: ${work.length * photos}, read: $read, wrong texts: $wrong');
}
