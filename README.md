# Dart PMQR

A minimal, **zero-dependency**, pure Dart QR code generator & reader.

Started as a port of [Paul Millr's QR](https://github.com/paulmillr/qr) (generation and core decoding) and the 
Dart [Yomu](https://github.com/rebaz94/yomu) library (detection and reading), combined into a single package.

> [!NOTE]
> **This project is mainly driven by AI.** The vast majority of the code, tests, and documentation
> were written by AI > agents working under human direction and review. Treat it accordingly: read the code, run the
> tests, and report > anything suspicious.

## Features

- **Generate** QR codes (versions 1–40, all error correction levels, automatic or manual
  encoding/version/mask selection).
- **Read** QR codes from raw pixel data (RGB, RGBA, or grayscale) — including **multiple codes in
  one image**.
- **Zero runtime dependencies** — pure Dart, no native code, usable everywhere Dart runs (VM,
  Flutter, Web).
- Fully tested with 100% business logic coverage.

## Installation

```yaml
dependencies:
  dart_pmqr: ^1.0.0
```

```dart
import 'package:dart_pmqr/dart_pmqr.dart';
```

## Examples

### 1. Generating a QR code

```dart
import 'package:dart_pmqr/dart_pmqr.dart';

void main() {
  // Simple: sensible defaults (medium ECC, auto version/encoding/mask, 2-module border).
  final qr = encodeQR(text: 'https://example.com');

  // Print to the terminal.
  print(qr.toASCII());

  // Full control over generation options.
  final custom = encodeQR(
    text: 'HELLO WORLD',
    opts: const QrOpts(
      ecc: ErrorCorrection.high,
      // low | medium | quartile | high
      encoding: EncodingType.alphanumeric,
      // auto-detected when omitted
      version: 2,
      // 1..40, smallest fitting version when omitted
      mask: 3,
      // 0..7, best mask when omitted
      border: 4,
      // quiet-zone width in modules
      scale: 4, // integer pixel scale factor
    ),
  );

  // Access the raw modules to render however you like (SVG, canvas, image, ...).
  for (var y = 0; y < custom.height; y++) {
    for (var x = 0; x < custom.width; x++) {
      final bool dark = custom.get(x: x, y: y);
      // draw a dark/light module at (x, y)
    }
  }
}
```

### 2. Detecting & decoding from an image

`QrDecoder` works on raw pixel bytes wrapped in a `QrImage`, so you can pair it with any image
loader. Here we use [`package:image`](https://pub.dev/packages/image) to load a PNG (only needed by *your* app — `dart_pmqr` 
itself has no dependencies):

```dart
import 'dart:io';

import 'package:dart_pmqr/dart_pmqr.dart';
import 'package:image/image.dart' as img;

void main() {
  final decoded = img.decodePng(File('qr.png').readAsBytesSync())!;
  final rgba = decoded.convert(numChannels: 4).getBytes(order: img.ChannelOrder.rgba);

  final image = QrImage(
    width: decoded.width,
    height: decoded.height,
    data: rgba,
    format: ImageFormat.rgba, // also: ImageFormat.rgb, ImageFormat.grayscale
  );

  // Decode a single code (throws if nothing is found).
  final result = QrDecoder.decode(image);
  print(result.text); // decoded payload
  print(result.bounds); // pixel bounding box in the source image
  print('v${result.version} ecc=${result.ecc} mask=${result.mask}');

  // Or decode every code in the image (never throws, deduplicated by payload).
  for (final r in QrDecoder.decodeMulti(image)) {
    print('${r.text} @ ${r.bounds}');
  }
}
```

Each `QrDecodeResult` includes the decoded `text`, pixel `bounds`, finder-pattern `points`,
`version`, module `size`, `ecc` level, `mask` index, and estimated `moduleSize`.

### 3. Detecting from a camera stream (Flutter)

Because the decoder consumes raw bytes, wiring it to a live camera feed (e.g. the
[`camera`](https://pub.dev/packages/camera) plugin) is straightforward. Grayscale frames are the
fastest path — on Android, the Y plane of a YUV420 frame is already a grayscale image:

```dart
import 'package:camera/camera.dart';
import 'package:dart_pmqr/dart_pmqr.dart';

var busy = false;

Future<void> startScanning(CameraController controller) async {
  await controller.startImageStream((CameraImage frame) {
    if (busy) return; // skip frames while a decode is in flight
    busy = true;
    try {
      // YUV420: plane 0 is luminance — use it directly as grayscale.
      final image = QrImage(
        width: frame.width,
        height: frame.height,
        data: frame.planes[0].bytes,
        format: ImageFormat.grayscale,
      );

      final results = QrDecoder.decodeMulti(image);
      for (final r in results) {
        print('Found QR: ${r.text} at ${r.bounds}');
      }
    } finally {
      busy = false;
    }
  });
}
```

On iOS (BGRA8888) convert the frame to RGBA/grayscale first, or feed the bytes with 
`ImageFormat.rgba` after reordering channels. For best throughput, decode frames on a background 
isolate and throttle to a few frames per second.

## API overview

| Symbol                         | Purpose                                                                                 |
|--------------------------------|-----------------------------------------------------------------------------------------|
| `encodeQR({text, opts})`       | Encode text into a QR code `Bitmap`.                                                    |
| `QrOpts`                       | Generation options: `ecc`, `encoding`, `version`, `mask`, `border`, `scale`.            |
| `Bitmap`                       | The module grid; `get(x:, y:)`, `toString()`, `toASCII()`, `scale(...)`, `border(...)`. |
| `QrImage`                      | Raw pixel input for decoding: `width`, `height`, `data`, `format`.                      |
| `QrDecoder.decode(image)`      | Decode a single QR code (throws when none found).                                       |
| `QrDecoder.decodeMulti(image)` | Decode all QR codes in an image (never throws).                                         |
| `QrDecodeResult`               | Decoded payload plus location and code parameters.                                      |

## Development

```bash
# Run the test suite
dart test test/

# Run tests with coverage (100% business logic coverage is required)
dart test --coverage=coverage
```

## Credits

- [Paul Millr's QR](https://github.com/paulmillr/qr) — the original TypeScript generator/reader this project ports.
- [Yomu](https://github.com/rebaz94/yomu) — the Dart QR reading library that informed the detection pipeline.

## License

See the repository for license details.
