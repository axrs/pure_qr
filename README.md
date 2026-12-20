# Pure QR

A QR code generator and reader in pure Dart, with **no runtime dependencies** and no native code.

It started as a port of [Paul Miller's qr](https://github.com/paulmillr/qr) (generation and core decoding) and
[Yomu](https://github.com/rebaz94/yomu) (detection), combined into one package.

> [!NOTE]
> **This project is mainly driven by AI.** AI agents wrote most of the code, tests and documentation, under human
> direction and review. Read the code, run the tests, and report anything suspicious.

- [Features](#features)
- [Installation](#installation)
- [Generate a code](#generate-a-code)
- [Read a code](#read-a-code)
- [Replace the codec in your tests](#replace-the-codec-in-your-tests)
- [API overview](#api-overview)
- [Performance](#performance)
- [Development](#development)

## Features

- **Generate** QR codes of versions 1–40 with every error correction level. The encoding, version and mask are
  automatic, or you choose them.
- **Read** one or more QR codes from raw RGB, RGBA or grayscale pixels, including rows with padding.
- **Get the image of a code** that was read: cropped, normalized or as modules.
- **Decode in the background** with `QrWorker`, which skips old camera frames.

| Platform | Generate and read | `QrWorker` |
|---|:---:|:---:|
| Dart VM and Flutter on mobile and desktop | Yes | Yes |
| Web | Yes | No, because the web has no isolates |

**Not supported:** kanji mode, for both generation and reading. The reader skips an ECI designator and reads the bytes as
UTF-8, or as Latin-1 if they are not valid UTF-8.

## Installation

Pure QR needs Dart 3.14.2 or later.

```yaml
dependencies:
  pure_qr: ^1.1.0
```

## Generate a code

`encodeQR` returns a `Bitmap` in which `true` is a dark module. The defaults are medium error correction and a border of
2 modules.

```dart
import 'package:pure_qr/pure_qr.dart';

void main() {
  final code = encodeQR(text: 'https://example.com');
  print(code.toASCII());
}
```

Use `QrOpts` to control the result, and `get` to draw the code in any format:

```dart
import 'package:pure_qr/pure_qr.dart';

void main() {
  final code = encodeQR(
    text: 'HELLO WORLD',
    opts: const QrOpts(
      ecc: ErrorCorrection.high,
      encoding: EncodingType.alphanumeric,
      version: 2,
      mask: 3,
      border: 4,
      scale: 4,
    ),
  );

  for (var y = 0; y < code.height; y++) {
    for (var x = 0; x < code.width; x++) {
      final isDark = code.get(x: x, y: y);
      // Draw the pixel at (x, y).
    }
  }
}
```

| Option | Values | Default |
|---|---|---|
| `ecc` | `low`, `medium`, `quartile`, `high` | `medium` |
| `encoding` | `numeric`, `alphanumeric`, `byte` | The smallest that fits the text |
| `version` | 1–40 | The smallest that fits the text |
| `mask` | 0–7 | The mask with the lowest penalty |
| `border` | Width of the quiet zone, in modules | 2 |
| `scale` | Pixels for each module | 1 |

The QR standard asks for a border of 4 modules. Use `border: 4` if the area around the code is not light.

`encodeQR` throws an `Exception` if the text does not fit.

## Read a code

### From an image file

The decoder reads raw pixels, so you can use any image loader. This example uses
[`image`](https://pub.dev/packages/image), which your app must add as a dependency:

```dart
import 'dart:io';

import 'package:image/image.dart' as img;
import 'package:pure_qr/pure_qr.dart';

void main() {
  final decoded = img.decodePng(File('qr.png').readAsBytesSync())!;
  final image = QrImage(
    width: decoded.width,
    height: decoded.height,
    data: decoded.convert(numChannels: 4).getBytes(order: img.ChannelOrder.rgba),
    format: ImageFormat.rgba,
  );

  for (final result in QrDecoder.decodeMulti(image)) {
    print('${result.text} at ${result.bounds}');
  }
}
```

| Method | Returns | If there is no code |
|---|---|---|
| `QrDecoder.decode` | The most prominent code | Throws an `Exception` |
| `QrDecoder.decodeMulti` | Every code | Returns an empty list |

Both methods throw an `ArgumentError` for options that are not valid.

Use `QrDecodeOptions` to choose what `decodeMulti` returns:

```dart
// One result for each label, also if two labels have the same text.
final labels = QrDecoder.decodeMulti(image, options: const QrDecodeOptions(uniqueOnly: false));

// Stop when one code is found.
final first = QrDecoder.decodeMulti(image, options: const QrDecodeOptions(stopAtFirst: true)).firstOrNull;
```

| Option | Effect on `decodeMulti` | Default |
|---|---|---|
| `uniqueOnly` | Returns only one code for each text | `true` |
| `stopAtFirst` | Stops when it has one code | `false` |

### From a camera

`QrWorker` decodes in a background isolate, so the UI stays smooth. While it decodes one frame, it keeps only the newest
of the frames that arrive. This example uses the [`camera`](https://pub.dev/packages/camera) plugin of Flutter:

```dart
import 'package:camera/camera.dart' hide ImageFormat;
import 'package:pure_qr/pure_qr.dart';

Future<void> startScanning(CameraController controller, QrWorker worker) async {
  await controller.startImageStream((frame) async {
    final plane = frame.planes.first;
    final image = QrImage(
      width: frame.width,
      height: frame.height,
      data: plane.bytes,
      // Android: the first plane of YUV420 is the brightness. iOS: BGRA.
      format: frame.format.group == ImageFormatGroup.bgra8888 ? ImageFormat.rgba : ImageFormat.grayscale,
      bytesPerRow: plane.bytesPerRow,
    );

    try {
      final result = await worker.decode(image);
      print('Found: ${result.text}');
    } on Exception {
      // The frame has no code, or a newer frame replaced it.
    }
  });
}
```

Always give `bytesPerRow`, because many cameras add padding to each row. `ImageFormat.rgba` also reads BGRA: the
brightness gives the same weight to red and blue.

Create one worker and use it for all the frames:

```dart
final worker = await QrWorker.spawn();
// Scan the frames.
await worker.dispose();
```

After `dispose`, each request completes with an `Exception`.

### Many images with no worker

If you decode many images in one isolate, use one `QrDecoderState` to reuse the large buffers. This gives the garbage
collector less work. Do not share a state between isolates. `QrWorker` already has its own state.

```dart
final state = QrDecoderState();

List<QrDecodeResult> readFrame(QrImage frame) => QrDecoder.decodeMulti(frame, state: state);
```

### Pixels with padding

`QrImage` calculates the layout of the pixels from `format`. If your data is different, set these two values:

```dart
final image = QrImage(
  width: width,
  height: height,
  data: bytes,
  format: ImageFormat.rgb,
  bytesPerRow: 2048, // Each row starts 2048 bytes after the previous row.
  pixelStride: 4, // Each RGB pixel uses 4 bytes.
);
```

### The image of the code

The options can ask for an image of each code:

```dart
final result = QrDecoder.decode(
  image,
  options: const QrDecodeOptions(
    resultImage: QrResultImageOptions(mode: QrResultImageMode.crop, padding: 8, maxDimension: 256),
  ),
);

final crop = result.resultImage!;
print('${crop.width}×${crop.height} pixels, ${crop.data.length} bytes');
```

| `mode` | Image | `format` |
|---|---|---|
| `none` (default) | No image | Any |
| `crop` | The part of the source around the code | `source`, `grayscale`, `rgba` |
| `normalized` | The code without perspective, one pixel for each module | `grayscale`, `rgba`, `binary` |
| `modules` | The modules that were decoded, one pixel for each module | `grayscale`, `binary` |
| `full` | The whole source image | Any |

The default `format` is `source`, so set it for `normalized` and `modules`. `padding` applies only to `crop`.
`maxDimension` makes a large image smaller, but never makes an image larger.

## Replace the codec in your tests

`encodeQR` and `QrDecoder` are static, so a test cannot replace them. `QrCodec` has the same functions as methods of an
object. Give it to your class:

```dart
class TicketPrinter {
  const TicketPrinter({this.codec = const QrCodec()});

  final QrCodec codec;

  Bitmap print(String id) => codec.encodeQR(text: id);
}
```

Then a test gives its own class, or a mock of a package such as [`mocktail`](https://pub.dev/packages/mocktail):

```dart
class FakeCodec extends Fake implements QrCodec {
  @override
  Bitmap encodeQR({required String text, QrOpts? opts}) => Bitmap.fromString('X');
}
```

`Fake` comes from `package:test`. It lets you implement only the methods that the test needs. `QrWorker` can be
implemented in the same way.

## API overview

| Symbol | Purpose |
|---|---|
| `encodeQR` | Encodes text to a `Bitmap` |
| `QrCodec` | The same functions as methods, which a test can replace: `encodeQR`, `decodeQR`, `decodeMultiQR` |
| `QrOpts` | The options of `encodeQR` |
| `Bitmap` | A grid of modules: `get`, `width`, `height`, `scale`, `border`, `toASCII` |
| `QrImage` | The pixels to decode: `width`, `height`, `data`, `format`, `bytesPerRow`, `pixelStride` |
| `QrDecoder` | Decodes one code (`decode`) or every code (`decodeMulti`) |
| `QrDecodeResult` | `text`, `bounds`, `points`, `version`, `size`, `ecc`, `mask`, `moduleSize`, `resultImage` |
| `QrDecodeOptions`, `QrResultImageOptions` | Choose which codes to return, and ask for an image of the code |
| `QrResultImage` | The image of the code, and its `sourceRect` in the source |
| `QrDecoderState` | Buffers to reuse between decodes |
| `QrWorker` | Decodes in a background isolate: `spawn`, `decode`, `decodeMulti`, `dispose` |

The package also exports its low-level parts, such as `QrInfo`, `Gf` and `Rs`.

## Performance

The table compares pure_qr with the latest commit of the JavaScript [`qr`](https://github.com/paulmillr/qr). Both
libraries encode the same text and decode the same pixels. Lower is better.

| Workload | pure_qr, JIT | pure_qr, AOT | `qr`, Node | `qr` is faster by |
|---|---:|---:|---:|---:|
| Encode version 1 (11 characters) | 0.011 ms | 0.010 ms | 0.006 ms | 1.7× |
| Encode version 22 (768 bytes) | 0.229 ms | 0.224 ms | 0.164 ms | 1.4× |
| Encode version 40 (768 bytes) | 0.571 ms | 0.600 ms | 0.394 ms | 1.5× |
| Decode version 1 (100×100) | 0.050 ms | 0.055 ms | 0.047 ms | 1.2× |
| Decode version 22 (218×218) | 1.365 ms | 1.867 ms | 0.466 ms | 4.0× |
| Decode version 40 (362×362) | 4.821 ms | 7.373 ms | 1.192 ms | 6.2× |

- **JIT** is `dart run` and the debug mode of Flutter. **AOT** is a compiled program and the release mode of Flutter.
- The last column compares `qr` with AOT.
- Each time is the average of one operation in 1 second, and the median of 5 rounds.
- A reused `QrDecoderState` gave almost the same times. It saves memory allocations, not time.
- Versions: Dart 3.14.2, Node 25.2.1, and `qr` at commit
  [`0ba1015`](https://github.com/paulmillr/qr/commit/0ba1015), 5 commits after 0.7.2.

The times depend on the computer. To measure them on yours, install git and Node.js 22.18 or later, then run:

```bash
task benchmark:compare
```

## Development

Install the tools of `.tool-versions`. The checks are tasks of [task](https://taskfile.dev/installation):

```bash
task fixtures   # Get the git submodules with the test fixtures (one time)
task check      # Run every check: format, analysis, imports, style, workflows and tests
task coverage   # Run the tests and write coverage/lcov.info
task benchmark  # Run the benchmarks of pure_qr
```

The tests cover 97% of the lines of `lib`. [AGENTS.md](AGENTS.md) has the rules of the workflow, and
[GUIDELINES.md](GUIDELINES.md) has the rules of the code.

## Credits

- [Paul Miller's qr](https://github.com/paulmillr/qr): the TypeScript generator and reader that this package ports.
- [Yomu](https://github.com/rebaz94/yomu): the Dart reader that the detection comes from.

## License

[MIT](LICENSE)
