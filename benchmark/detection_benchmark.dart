// The output of a benchmark goes to the terminal.
// ignore_for_file: avoid_print
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:image/image.dart' as img;
import 'package:pure_qr/pure_qr.dart';

/// The photos of BoofCV. A text file next to each photo has the corners of its codes.
const _photos = 'test/vectors/boofcv-v3/detection';

typedef _Corner = ({double x, double y});

/// The number of codes in some photos, the number of codes that the decoder read, and the time.
typedef _Score = ({int codes, int read, int unmarked, int microseconds});

/// Counts the codes that `QrDecoder.decodeMulti` reads in the photos of each category.
///
/// The names of categories are optional arguments, for example `lots`. The option `--jobs=1` gives the best times.
Future<void> main(List<String> args) async {
  final names = args.where((arg) => !arg.startsWith('--')).toList();
  final folders = [
    for (final folder in Directory(_photos).listSync().whereType<Directory>())
      if (names.isEmpty || names.contains(_nameOf(folder))) folder,
  ]..sort((a, b) => a.path.compareTo(b.path));
  if (folders.isEmpty) throw StateError('No photos in $_photos. Run "task fixtures" first.');

  print('${'category'.padRight(14)}    read /  codes   rate  unmarked  ms per photo');
  final scores = await _scoreAll(folders, jobs: _jobsOf(args));
  var total = (codes: 0, read: 0, unmarked: 0, microseconds: 0);
  var photos = 0;
  for (final (index, folder) in folders.indexed) {
    final results = scores[index];
    final score = results.fold((codes: 0, read: 0, unmarked: 0, microseconds: 0), _add);
    _report(_nameOf(folder), score, photos: results.length);
    total = _add(total, score);
    photos += results.length;
  }
  _report('all', total, photos: photos);
}

int _jobsOf(List<String> args) {
  final option = args.where((arg) => arg.startsWith('--jobs=')).firstOrNull;
  return option == null ? math.max(1, Platform.numberOfProcessors ~/ 2) : int.parse(option.split('=').last);
}

/// Returns the scores of the photos of each folder. Up to [jobs] isolates read the photos.
Future<List<List<_Score>>> _scoreAll(List<Directory> folders, {required int jobs}) async {
  final scores = [for (final _ in folders) <_Score>[]];
  final work = [
    for (final (index, folder) in folders.indexed)
      for (final photo in _photosOf(folder)) (index: index, path: photo.path),
  ].iterator;
  Future<void> run() async {
    while (work.moveNext()) {
      final (:index, :path) = work.current;
      scores[index].add(await Isolate.run(() => _scorePhoto(path)));
    }
  }

  await Future.wait([for (var i = 0; i < jobs; i++) run()]);
  return scores;
}

Iterable<File> _photosOf(Directory folder) =>
    folder.listSync().whereType<File>().where((file) => RegExp(r'\.(jpg|png)$').hasMatch(file.path));

String _nameOf(Directory folder) => folder.uri.pathSegments.lastWhere((segment) => segment.isNotEmpty);

_Score _scorePhoto(String path) {
  final image = _readImage(path);
  final rotate = _rotationOf(path, width: image.width, height: image.height);
  final codes = [
    for (final corners in _readCorners(path.replaceFirst(RegExp(r'\.\w+$'), '.txt'))) corners.map(rotate).toList(),
  ];
  final watch = Stopwatch()..start();
  final results = QrDecoder.decode(image, options: const QrDecodeOptions(uniqueOnly: false)).valueOrNull ?? const [];
  watch.stop();

  final found = <int>{};
  var unmarked = 0;
  for (final result in results) {
    final index = codes.indexWhere((corners) => _contains(corners, _centerOf(result.bounds)));
    index == -1 ? unmarked++ : found.add(index);
  }
  return (codes: codes.length, read: found.length, unmarked: unmarked, microseconds: watch.elapsedMicroseconds);
}

/// Returns the function that moves a corner of the file to its position in the photo of [width] x [height] pixels.
///
/// The loader turns a photo as its EXIF data asks, but the corners are for the photo before the turn.
_Corner Function(_Corner) _rotationOf(String path, {required int width, required int height}) {
  final exif = path.endsWith('.jpg') ? img.decodeJpgExif(File(path).readAsBytesSync()) : null;
  return switch (exif?.imageIfd.orientation) {
    3 => (corner) => (x: width - corner.x, y: height - corner.y),
    6 => (corner) => (x: width - corner.y, y: corner.x),
    8 => (corner) => (x: corner.y, y: height - corner.x),
    null || 0 || 1 => (corner) => corner,
    final other => throw StateError('The benchmark cannot read the EXIF orientation $other of $path'),
  };
}

QrImage _readImage(String path) {
  final decoded = img.decodeImage(File(path).readAsBytesSync());
  if (decoded == null) throw StateError('Cannot read $path');
  final image = decoded.convert(format: img.Format.uint8, numChannels: 4);
  final data = image.getBytes(order: img.ChannelOrder.rgba);
  return QrImage(width: image.width, height: image.height, data: data, format: .rgba);
}

/// Reads the four corners of each code.
///
/// The file has the `x` and the `y` of each corner. Some files have a line for each code, and others for each corner.
/// Some files mark one code two times. The function keeps the first mark.
List<List<_Corner>> _readCorners(String path) {
  final numbers = [
    for (final line in File(path).readAsLinesSync())
      if (line.startsWith(RegExp('[-0-9]'))) ...line.trim().split(RegExp(r'\s+')).map(double.parse),
  ];
  final marks = {for (final code in numbers.slices(8)) code.join(' '): code};
  return [
    for (final code in marks.values) [for (final corner in code.slices(2)) (x: corner.first, y: corner.last)],
  ];
}

extension on List<double> {
  /// Returns the parts of the list with [length] elements.
  Iterable<List<double>> slices(int length) sync* {
    for (var i = 0; i + length <= this.length; i += length) {
      yield sublist(i, i + length);
    }
  }
}

_Corner _centerOf(QrBounds bounds) => (x: (bounds.minX + bounds.maxX) / 2, y: (bounds.minY + bounds.maxY) / 2);

/// Returns `true` if [point] is in the polygon with these [corners].
bool _contains(List<_Corner> corners, _Corner point) {
  var isInside = false;
  for (var i = 0; i < corners.length; i++) {
    final a = corners[i];
    final b = corners[(i + 1) % corners.length];
    if ((a.y > point.y) == (b.y > point.y)) continue;
    if (point.x < (b.x - a.x) * (point.y - a.y) / (b.y - a.y) + a.x) isInside = !isInside;
  }
  return isInside;
}

_Score _add(_Score a, _Score b) => (
  codes: a.codes + b.codes,
  read: a.read + b.read,
  unmarked: a.unmarked + b.unmarked,
  microseconds: a.microseconds + b.microseconds,
);

void _report(String name, _Score score, {required int photos}) {
  final rate = (100 * score.read / score.codes).toStringAsFixed(1);
  final time = (score.microseconds / photos / 1000).toStringAsFixed(0);
  print(
    '${name.padRight(14)} ${'${score.read}'.padLeft(7)} / ${'${score.codes}'.padLeft(6)} ${rate.padLeft(5)}% '
    '${'${score.unmarked}'.padLeft(9)} ${time.padLeft(13)}',
  );
}
