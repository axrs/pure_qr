# pure_codes

Generates barcodes and 2D codes, and reads them from raw pixels, in pure Dart with **zero dependencies**. The package has
the codes that are not QR codes. For QR codes, use [pure_qr](https://pub.dev/packages/pure_qr): the two packages are isolated, and neither needs the other.

| Code | Generate | Read | Status |
|---|---|---|---|
| [Code 128, GS1-128, EAN-13, EAN-8, UPC-A, UPC-E, Code 39, Code 93, ITF-14, Interleaved 2 of 5, Codabar, GS1 DataBar, GS1 DataBar Expanded, their stacked forms, Pharmacode](doc/barcodes.md) | `encodeBarcode` | `BarcodeDecoder` | Standard barcodes |
| [Aztec](doc/aztec.md) | `encodeAztec` | `AztecDecoder` | Standard 2D code |
| [Data Matrix](doc/data_matrix.md) | `encodeDataMatrix` | `DataMatrixDecoder` | Standard 2D code, also for GS1 data |
| [PDF417](doc/pdf417.md) | `encodePdf417` | `Pdf417Decoder` | Standard stacked code |
| [MaxiCode](doc/maxi_code.md) | `encodeMaxiCode` | `MaxiCodeDecoder` | Standard 2D code on parcels |
| [ArUco 4x4, 5x5 and 6x6, AprilTag 36h11, 25h9 and 16h5](doc/aruco.md) | `encodeAruco` | `ArucoDecoder` | Markers for robots and augmented reality |
| [Ring Code](doc/ring_code.md) | `encodeRing` | `RingDecoder` | Experimental: the format can still change |

```yaml
dependencies:
  pure_codes: ^1.0.0
```

## Scan for the codes that you need

`CodeDecoder` reads all the kinds of code of this package. Use `formats` to select the kinds, or to disable some of them:

```dart
import 'package:pure_codes/pure_codes.dart';

void scan(CodeImage image) {
  // Each kind.
  final all = CodeDecoder.decode(image);
  // Only products.
  final products = CodeDecoder.decode(image, formats: {.ean13, .ean8, .upcA, .upcE});
  // Each kind, but not the Ring Code.
  final noRing = CodeDecoder.decode(image, formats: CodeFormat.allExcept({.ring}));

  for (final code in [all, products, noRing].expand((result) => result.valueOrNull ?? const <ScannedCode>[])) {
    print('${code.format.name}: ${code.text} at ${code.corners}');
  }
}
```

The decoder does not give a code of a disabled kind. The time for a simulated image with 1 megapixel and some noise:

| `formats` | Image of an EAN-13 | Image with no code |
|---|---:|---:|
| All | 171 ms | 36 ms |
| `CodeFormat.barcodes` | 24 ms | 4 ms |
| `{.ean13}` | 13 ms | 4 ms |
| `{.aztec}` | 39 ms | 4 ms |
| `{.dataMatrix}` | 46 ms | 5 ms |
| `{.pdf417}` | 14 ms | 3 ms |
| `{.maxiCode}` | 16 ms | 18 ms |
| `CodeFormat.aprilTags` | 24 ms | 4 ms |
| `CodeFormat.arucoMarkers` | 24 ms | 4 ms |
| `{.ring}` | 67 ms | 11 ms |
| `{.ean13, .dataMatrix}` | 60 ms | 9 ms |

A photo with much detail needs more time than these images. For the 536 photos of BoofCV, which have up to 12 megapixels, a
scan for all the kinds needs 1.2 s on average, with 8 photos at the same time.

- The decoders share the work that they have in common: the gray image, its smaller copies, the dark areas and the lines. The
  fast searches are first. With `stopAtFirst`, the slow ones do not run if a fast one finds a code.
- The barcodes share one search, and the ArUco markers and AprilTags also. To disable only some of a family does not save much time, but it
  prevents wrong reads.
- `allExcept` includes the kinds that a later version adds. To prevent this, give the kinds that you need.
- For one family of codes, `BarcodeDecoder`, `AztecDecoder`, `DataMatrixDecoder`, `Pdf417Decoder`,
  `MaxiCodeDecoder`, `ArucoDecoder` and `RingDecoder` give more details in their results.
- This package does not read QR codes. Use pure_qr for them.

## The same usage as pure_qr

The two packages do not need each other, but a code of the one works as a code of the other:

| Step | pure_qr | pure_codes |
|---|---|---|
| Encode | `encodeQR(text: …)`, `encodeMicroQr(text: …)`, `encodeRmqr(text: …)` | `encodeAztec(text: …)`, `encodeBarcode(text: …, format: …)` and the others |
| Draw | `toSvg()`, `toImage()`, `toBitmap()` | `toSvg()`, `toImage()`, `toBitmap()` |
| Read | `QrDecoder.decode(image, stopAtFirst: …)` | `CodeDecoder.decode(image, stopAtFirst: …)` |
| Use a result | `text`, `corners` | `text`, `corners`, `format` |
| Find a problem | `QrResult`: `QrSuccess` or `QrFailure` | `CodeResult`: `CodeSuccess` or `CodeFailure` |

- The pixels are a `QrImage` in pure_qr and a `CodeImage` in pure_codes, with the same fields.
- The two packages have a `Bitmap`, an `ErrorCorrection` and an `ImageFormat`. If one file uses both packages, give one of
  them a prefix: `import 'package:pure_codes/pure_codes.dart' as codes;`.
- `QrDecoder` returns one result for each text. To get two labels with the same text, use
  `QrDecodeOptions(uniqueOnly: false)`. The decoders of pure_codes always return the two.
- Only pure_qr has styles, PNG files and a background worker.

## Barcodes

<img src="doc/images/code128.svg" width="320" alt="A Code 128"> <img src="doc/images/ean13.svg" width="190" alt="An EAN-13"> <img src="doc/images/databar.svg" width="160" alt="A GS1 DataBar">

```dart
import 'package:pure_codes/pure_codes.dart';

void main() {
  // The function adds the check digit: 4006381333931.
  final code = encodeBarcode(text: '400638133393', format: .ean13).valueOrNull;
  if (code == null) return;
  // The number is below the bars, as on a product. Without `showText`, there are only bars.
  print(code.toSvg(showText: true));

  final results = BarcodeDecoder.decode(code.toImage(), formats: {.ean13, .code128}).valueOrNull ?? const [];
  for (final result in results) {
    print('${result.format.name}: ${result.text} at ${result.corners}');
  }
}
```

`toSvg`, `toImage` and `toBitmap` have `showText` for the text of the code, and `label` for a different text.

See [the formats, the text below the bars, the limits and the results](doc/barcodes.md).

## Aztec

<img src="doc/images/aztec.svg" width="144" alt="An Aztec code">

```dart
import 'package:pure_codes/pure_codes.dart';

void main() {
  final code = encodeAztec(text: 'https://github.com/axrs/pure_qr').valueOrNull;
  if (code == null) return;
  print(code.toSvg());

  final results = AztecDecoder.decode(code.toImage()).valueOrNull ?? const <AztecResult>[];
  for (final result in results) {
    print('${result.text} at ${result.corners}');
  }
}
```

See [the limits and the results](doc/aztec.md).

## Data Matrix

<img src="doc/images/data_matrix.svg" width="144" alt="A Data Matrix">

```dart
import 'package:pure_codes/pure_codes.dart';

void main() {
  final code = encodeDataMatrix(text: 'https://github.com/axrs/pure_qr').valueOrNull;
  if (code == null) return;
  print(code.toSvg());

  final results = DataMatrixDecoder.decode(code.toImage()).valueOrNull ?? const <DataMatrixResult>[];
  for (final result in results) {
    print('${result.text} at ${result.corners}');
  }
}
```

See [the limits and the results](doc/data_matrix.md).

## PDF417

<img src="doc/images/pdf417.svg" width="320" alt="A PDF417">

```dart
import 'package:pure_codes/pure_codes.dart';

void main() {
  final code = encodePdf417(text: 'https://github.com/axrs/pure_qr').valueOrNull;
  if (code == null) return;
  print(code.toSvg());

  final results = Pdf417Decoder.decode(code.toImage()).valueOrNull ?? const <Pdf417Result>[];
  for (final result in results) {
    print('${result.text} at ${result.corners}');
  }
}
```

See [the options, the limits and the results](doc/pdf417.md).

## MaxiCode

<img src="doc/images/maxi_code.svg" width="160" alt="A MaxiCode">

```dart
import 'package:pure_codes/pure_codes.dart';

void main() {
  // The carrier is optional: the postal code, the country and the service of a parcel.
  const carrier = MaxiCodeCarrier(postalCode: '152382802', country: 840, service: 1);
  final code = encodeMaxiCode(text: 'PARCEL 1 OF 2', carrier: carrier).valueOrNull;
  if (code == null) return;
  print(code.toSvg());

  final results = MaxiCodeDecoder.decode(code.toImage()).valueOrNull ?? const <MaxiCodeResult>[];
  for (final result in results) {
    print('${result.text} for ${result.carrier?.postalCode} at ${result.corners}');
  }
}
```

See [the options, the limits and the results](doc/maxi_code.md).

## ArUco markers and AprilTags

<img src="doc/images/aruco.svg" width="112" alt="An ArUco marker">

```dart
import 'package:pure_codes/pure_codes.dart';

void main() {
  // For an AprilTag, use for example the format .aprilTag36h11.
  final marker = encodeAruco(id: 23, format: .aruco4x4).valueOrNull;
  if (marker == null) return;
  print(marker.toSvg());

  final results = ArucoDecoder.decode(marker.toImage(), formats: {.aruco4x4}).valueOrNull ?? const <ArucoResult>[];
  for (final result in results) {
    print('Marker ${result.id} at ${result.corners}');
  }
}
```

See [the dictionaries, the limits and the results](doc/aruco.md).

## Ring Code

<img src="doc/images/ring_code.png" width="144" alt="A Ring Code">

```dart
import 'package:pure_codes/pure_codes.dart';

void main() {
  final code = encodeRing(text: 'https://github.com/axrs/pure_qr').valueOrNull;
  if (code == null) return;
  print(code.toSvg());

  final results = RingDecoder.decode(code.toImage(border: 4)).valueOrNull ?? const <RingResult>[];
  for (final result in results) {
    print('${result.text} at ${result.corners}');
  }
}
```

**The camera of a phone cannot read a Ring Code**; only this package can. It has only been tested with simulated photos. See
[the format and all the results](doc/ring_code.md), and the [design log](doc/ring_code_notes.md) with the failures.

## Structure

| Path | What it has |
|---|---|
| `lib/pure_codes.dart` | The exports: the public API |
| `lib/src/code_decoder.dart`, `code_format.dart`, `scanned_code.dart` | The decoder for all the kinds of code, and the kinds that it can look for |
| `lib/src/core/` | The parts that each code can use: the image, the result, the bitmap, the threshold, the search for squares, the perspective and Reed-Solomon |
| `lib/src/aruco/` | The ArUco markers and the AprilTags, with the tables of the dictionaries |
| `lib/src/aztec/` | The Aztec code |
| `lib/src/barcode/` | The barcodes |
| `lib/src/datamatrix/` | The Data Matrix |
| `lib/src/maxicode/` | The MaxiCode, with the table of its modules |
| `lib/src/pdf417/` | The PDF417, with the table of its patterns |
| `lib/src/ring/` | The Ring Code |

A new code gets its own folder in `lib/src`, next to `ring`, a value in `CodeFormat`, and a search in
`CodeDecoder`. The rules are the same as for pure_qr: see
[AGENTS.md](../AGENTS.md) and [GUIDELINES.md](../GUIDELINES.md). A public operation that can fail returns a `CodeResult`: a
`CodeSuccess` or a `CodeFailure`.

Run `task codes` at the root of the repository to run every check, `task benchmark:barcode` for the
barcodes and the PDF417 in simulated photos, and `task benchmark:matrix` for the 2D codes and the comparison with a QR code.

## License

[MIT](LICENSE)
