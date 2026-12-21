import 'dart:convert';
import 'dart:io';

import 'package:pure_qr/pure_qr.dart';

import 'workload.dart';

/// Measures pure_qr and writes a JSON list to stdout: the average time of each workload, in microseconds.
///
/// The arguments are the data folder and the length of the measurement in milliseconds.
void main(List<String> arguments) {
  final [folder, milliseconds] = arguments;
  final window = Duration(milliseconds: int.parse(milliseconds));
  final times = [
    for (final workload in readWorkloads(folder: folder)) _measure(_operationOf(workload), window: window),
  ];
  stdout.writeln(jsonEncode(times));
}

void Function() _operationOf(Workload workload) {
  final data = workload.image;
  if (data == null) {
    final options = QrOpts(version: workload.version);
    // The JavaScript qr gives the modules with a border of 2. Thus the time includes `toBitmap`.
    return () => encodeQR(text: workload.text, opts: options).valueOrNull?.toBitmap();
  }

  final image = QrImage(width: workload.side, height: workload.side, data: data, format: .grayscale);
  final state = workload.reuse ? QrDecoderState() : null;
  return () {
    final text = QrDecoder.decode(
      image,
      state: state,
      options: const QrDecodeOptions(stopAtFirst: true),
    ).valueOrNull?.firstOrNull?.text;
    if (text != workload.text) throw StateError('${workload.name}: the text is wrong');
  };
}

double _measure(void Function() operation, {required Duration window}) {
  // The warm-up lets the compiler optimize the code before the measurement.
  _run(operation, window: window ~/ 4);
  return _run(operation, window: window);
}

double _run(void Function() operation, {required Duration window}) {
  final watch = Stopwatch()..start();
  var count = 0;
  while (watch.elapsed < window) {
    operation();
    count++;
  }
  return watch.elapsedMicroseconds / count;
}
