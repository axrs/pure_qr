import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:pure_qr/pure_qr.dart';

/// One operation that each library does in the comparison.
class Workload {
  /// Creates a workload. An encode workload has no [image].
  const Workload({
    required this.name,
    required this.text,
    required this.version,
    this.image,
    this.side = 0,
    this.reuse = false,
  });

  /// Reads a workload from the [json] of [toJson]. The image is a file in [folder].
  factory Workload.fromJson(Map<String, Object?> json, {required String folder}) {
    final image = json['image'] as String?;
    return Workload(
      name: json['name']! as String,
      text: json['text']! as String,
      version: json['version']! as int,
      image: image == null ? null : File('$folder/$image').readAsBytesSync(),
      side: json['side']! as int,
      reuse: json['reuse']! as bool,
    );
  }

  /// The name in the table of results.
  final String name;

  /// The text to encode, or the text that the image contains.
  final String text;

  /// The version of the QR code.
  final int version;

  /// The grayscale pixels to decode.
  final Uint8List? image;

  /// The width and the height of [image], in pixels.
  final int side;

  /// `true` if the decoder uses one `QrDecoderState` for all the operations.
  final bool reuse;

  /// Describes the workload. [image] is the name of the file that has the pixels.
  Map<String, Object?> toJson({String? image}) => {
    'name': name,
    'text': text,
    'version': version,
    'image': image,
    'side': side,
    'reuse': reuse,
  };
}

/// The file in the data folder that describes the workloads.
const kWorkloadFile = 'workloads.json';

/// The text of the version 1 codes.
const kSmallText = 'HELLO WORLD';

/// The text of the large codes: 768 bytes in byte mode.
final kLargeText = 'The quick brown fox jumps over the lazy dog. 0123456789 -- pure'.padRight(64, '.') * 12;

/// The workloads of the comparison.
List<Workload> createWorkloads() => [
  const Workload(name: 'Encode version 1 (11 characters)', text: kSmallText, version: 1),
  Workload(name: 'Encode version 22 (768 bytes)', text: kLargeText, version: 22),
  Workload(name: 'Encode version 40 (768 bytes)', text: kLargeText, version: 40),
  for (final reuse in [false, true]) ...[
    _decode(text: kSmallText, version: 1, scale: 4, reuse: reuse),
    _decode(text: kLargeText, version: 22, scale: 2, reuse: reuse),
    _decode(text: kLargeText, version: 40, scale: 2, reuse: reuse),
  ],
];

Workload _decode({required String text, required int version, required int scale, required bool reuse}) {
  final code = _encode(
    text: text,
    opts: QrOpts(version: version),
    scale: scale,
  );
  final image = Uint8List(code.width * code.height);
  for (var i = 0; i < image.length; i++) {
    image[i] = code.get(x: i % code.width, y: i ~/ code.width) ? 0 : 255;
  }
  return Workload(
    name: 'Decode version $version (${code.width}×${code.height})${reuse ? ', reused state' : ''}',
    text: text,
    version: version,
    image: image,
    side: code.width,
    reuse: reuse,
  );
}

/// Writes [workloads] to [folder], so that each program reads the same bytes.
void writeWorkloads(List<Workload> workloads, {required String folder}) {
  final descriptions = <Map<String, Object?>>[];
  for (final (index, workload) in workloads.indexed) {
    final image = workload.image;
    if (image == null) {
      descriptions.add(workload.toJson());
      continue;
    }
    final file = 'image_$index.bin';
    File('$folder/$file').writeAsBytesSync(image);
    descriptions.add(workload.toJson(image: file));
  }
  File('$folder/$kWorkloadFile').writeAsStringSync(jsonEncode(descriptions));
}

/// Reads the workloads that [writeWorkloads] wrote to [folder].
List<Workload> readWorkloads({required String folder}) {
  final descriptions = jsonDecode(File('$folder/$kWorkloadFile').readAsStringSync()) as List<Object?>;
  return [
    for (final each in descriptions) .fromJson(each! as Map<String, Object?>, folder: folder),
  ];
}

/// Returns the code of [text]. Stops the benchmark if the encoder fails.
Bitmap _encode({required String text, QrOpts? opts, int scale = 1}) => switch (encodeQR(text: text, opts: opts)) {
  QrSuccess(:final value) => value.toBitmap(scale: scale),
  final QrFailure<QrSymbol> failure => throw StateError('$failure'),
};
