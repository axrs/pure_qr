# Pure QR

A minimal, **zero-dependency**, pure Dart QR code generator & reader.

Started as a port of [Paul Millr's QR](https://github.com/paulmillr/qr) (generation and core decoding) and the Dart 
[Yomu](https://github.com/rebaz94/yomu) library (detection and reading), combined into a single package.

> [!NOTE]
> **This project is mainly driven by AI.** The vast majority of the code, tests, and documentation
> were written by AI agents working under human direction and review. Treat it accordingly: read the
> code, run the tests, and report anything suspicious.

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
  pure_qr: ^1.0.0
```

```dart
import 'package:pure_qr/pure_qr.dart';
```

## Examples

### 1. Generating a QR code

```dart
import 'package:pure_qr/pure_qr.dart';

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
loader. Here we use [`package:image`](https://pub.dev/packages/image) to load a PNG (only needed by
*your* app — `pure_qr`
itself has no dependencies):

```dart
import 'dart:io';

import 'package:pure_qr/pure_qr.dart';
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

### 3. Extracting QR result images

You can request optional image data for the decoded QR code (cropped, perspective-corrected, or the
raw module matrix).

```dart
final options = QrDecodeOptions(
  resultImage: QrResultImageOptions(
    mode: QrResultImageMode.normalized, // perspective-corrected square
    format: QrResultImageFormat.grayscale,
    maxDimension: 256, // limit output size
  ),
);

final result = QrDecoder.decode(image, options: options);
final resultImage = result.resultImage;

if (resultImage != null) {
  print('Extracted image: ${resultImage.width}x${resultImage.height}');
  // use resultImage.data (Uint8List)
}
```

### 4. Detecting from a camera stream (Flutter)

Because the decoder consumes raw bytes, wiring it to a live camera feed (e.g. the
[`camera`](https://pub.dev/packages/camera) plugin) is straightforward. Grayscale frames are the
fastest path — on Android, the Y plane of a YUV420 frame is already a grayscale image:

```dart
import 'package:camera/camera.dart';
import 'package:pure_qr/pure_qr.dart';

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

### 5. High-performance decoding (State reuse)

For video streams or high-frequency decoding, you can reuse internal buffers to significantly
reduce garbage collection pressure. The `QrDecoderState` pools large allocations like the
luminance buffer and binarization scratchpad:

```dart

final state = QrDecoderState();

void onFrame(QrImage frame) {
  // Pass the state to reuse its internal buffers.
  // The state is not thread-safe; use one per isolate/thread.
  final results = QrDecoder.decodeMulti(frame, state: state);
  // ...
}
```

### 6. Background decoding with QrWorker

For even better performance, especially in UI apps, use `QrWorker` to move decoding to a
background isolate. It handles isolate spawning, uses `TransferableTypedData` for efficient
zero-copy memory sharing, and **automatically manages its own `QrDecoderState`** to reuse
buffers between frames:

```dart
final worker = await QrWorker.spawn();

// The worker supports "latest wins" backpressure: if a new frame arrives
// while the previous one is still decoding, the old one is dropped.
// It also reuses internal buffers internally to minimize GC pressure.
try {
  final result = await worker.decode(image);
  print('Found: ${result.text}');
} catch (e) {
  // Handle 'Superseded by a newer frame' or actual decode errors.
}

// When done:
await worker.dispose();
```

### 7. Working with custom strides

If your image data has padding at the end of rows (bytes-per-row > width * bytes-per-pixel)
or non-standard pixel spacing, use `bytesPerRow` and `pixelStride`:

```dart
final image = QrImage(
  width: width,
  height: height,
  data: bytes,
  format: ImageFormat.rgb,
  bytesPerRow: 2048,
  // e.g. row alignment
  pixelStride: 4, // e.g. RGB data in a 4-byte-per-pixel buffer
);
```

## API overview

| Symbol                         | Purpose                                                                                 |
|--------------------------------|-----------------------------------------------------------------------------------------|
| `encodeQR({text, opts})`       | Encode text into a QR code `Bitmap`.                                                    |
| `QrOpts`                       | Generation options: `ecc`, `encoding`, `version`, `mask`, `border`, `scale`.            |
| `Bitmap`                       | The module grid; `get(x:, y:)`, `toString()`, `toASCII()`, `scale(...)`, `border(...)`. |
| `QrImage`                      | Raw pixel input for decoding: `width`, `height`, `data`, `format`.                      |
| `QrDecoder.decode(image)`      | Decode a single QR code (throws when none found).                                       |
| `QrDecoder.decodeMulti(image)` | Decode all QR codes in an image (never throws).                                         |
| `QrDecodeOptions`              | Decoding options: `resultImage` extraction settings.                                    |
| `QrResultImageOptions`         | Image extraction: `mode`, `format`, `padding`, `maxDimension`.                          |
| `QrResultImage`                | Extracted image data: `width`, `height`, `data`, `format`, `sourceRect`.                |
| `QrDecoderState`               | Reusable buffers to reduce GC pressure during repeated decodes.                         |
| `QrWorker`                     | Background isolate decoder with zero-copy data transfer.                                |
| `QrDecodeResult`               | Decoded payload plus location and code parameters.                                      |

## Performance

`pure_qr` is benchmarked against the foundation JavaScript
[`qr`](https://github.com/paulmillr/qr) library using identical workloads: the same texts are
encoded with the same options, and the decoders consume byte-for-byte identical grayscale images.
Numbers below were measured on the same machine (Dart 3.12.2 VM vs Node v25.9.0). Each figure is
the **average time per operation** (total elapsed time ÷ operations completed) over a 2-second
measurement window after a 500 ms warmup, alongside the resulting throughput in operations per
second.

| Workload                         | pure_qr (no reuse) | pure_qr (reuse) | qr js (reference) | Relative (reuse) |
|----------------------------------|-------------------:|----------------:|------------------:|-----------------:|
| encode small (v1, medium ECC)    |          186.52 µs |               - |         221.55 µs |     1.19× faster |
| encode large (768 bytes, medium) |        4,745.58 µs |               - |       4,107.56 µs |          ~parity |
| decode small v1 (scale 4)        |           70.51 µs |        72.23 µs |         131.86 µs |     1.83× faster |
| decode large (scale 2)           |          832.54 µs |       829.67 µs |       1,205.00 µs |     1.45× faster |

On average, `pure_qr` encodes a small QR code in ~0.19 ms and a large (768-byte) one in
~4.7 ms; decoding averages ~0.07 ms for a small code and ~0.83 ms for a large one. Reusing
`QrDecoderState` significantly reduces GC pressure for video streams, though raw CPU time per
operation remains similar on the VM. In short: encoding performance is on par with the
JavaScript original, and decoding is ~1.4–1.8× faster. Absolute numbers vary by hardware —
rerun the benchmarks yourself:

```bash
# Dart side (also exports the decode test images to benchmark/compare/data)
dart run benchmark/compare/pmqr_compare_benchmark.dart

# JavaScript side (runs the TypeScript sources cloned in ./qr, requires Node 22.6+)
node benchmark/compare/js_compare_benchmark.mjs
```

## Development

Install the tools of `.tool-versions`. The checks are tasks of [task](https://taskfile.dev/installation):

```bash
# Get the git submodules that have the fixtures of the tests (one time)
task fixtures

# Run every check: format, analysis, imports, style, workflows and tests
task check

# Run tests with coverage (100% business logic coverage is required)
task coverage
```

[AGENTS.md](AGENTS.md) has the rules of the workflow, and [GUIDELINES.md](GUIDELINES.md) has the rules of the code.

## Credits

- [Paul Millr's QR](https://github.com/paulmillr/qr) — the original TypeScript generator/reader this project ports.
- [Yomu](https://github.com/rebaz94/yomu) — the Dart QR reading library that informed the detection pipeline.

## License

See the repository for license details.
