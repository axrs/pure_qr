# pure_codes

Generates barcodes and 2D codes, and reads them from raw pixels, in pure Dart with **zero dependencies**. The package has
the codes that are not QR codes. For QR codes, use [pure_qr](../README.md): the two packages are isolated, and neither needs the other.

| Code | Generate | Read | Status |
|---|---|---|---|
| [Code 128, GS1-128, EAN-13, EAN-8, UPC-A, UPC-E](doc/barcodes.md) | `encodeBarcode` | `BarcodeDecoder` | Standard barcodes |
| [Ring Code](doc/ring_code.md) | `encodeRing` | `RingDecoder` | Experimental: the format can still change |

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

The decoder does not give a code of a disabled kind. The time for a photo with 1 megapixel:

| `formats` | Photo of an EAN-13 | Photo with no code |
|---|---:|---:|
| All | 280 ms | 484 ms |
| `CodeFormat.barcodes` | 52 ms | 195 ms |
| `{.ean13}` | 61 ms | 189 ms |
| `{.ring}` | 212 ms | 278 ms |

- The barcodes share one search. To disable only some of them does not save much time, but it prevents wrong reads.
- `allExcept` includes the kinds that a later version adds. To prevent this, give the kinds that you need.
- For one family of codes, `BarcodeDecoder` and `RingDecoder` give more details in their results.
- This package does not read QR codes. Use pure_qr for them.

## Barcodes

<img src="doc/images/code128.svg" width="320" alt="A Code 128"> <img src="doc/images/ean13.svg" width="190" alt="An EAN-13">

```dart
import 'package:pure_codes/pure_codes.dart';

void main() {
  // The function adds the check digit: 4006381333931.
  final code = encodeBarcode(text: '400638133393', format: .ean13).valueOrNull;
  if (code == null) return;
  print(code.toSvg());

  final results = BarcodeDecoder.decode(code.toImage(), formats: {.ean13, .code128}).valueOrNull ?? const [];
  for (final result in results) {
    print('${result.format.name}: ${result.text} at ${result.corners}');
  }
}
```

See [the formats, the limits and the results](doc/barcodes.md).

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
| `lib/src/core/` | The parts that each code can use: the image, the result, the bitmap, the threshold, the perspective and Reed-Solomon |
| `lib/src/barcode/` | The barcodes: Code 128, EAN and UPC |
| `lib/src/ring/` | The Ring Code |

A new code gets its own folder in `lib/src`, next to `ring`, a value in `CodeFormat`, and a search in
`CodeDecoder`. The rules are the same as for pure_qr: see
[AGENTS.md](../AGENTS.md) and [GUIDELINES.md](../GUIDELINES.md). A public operation that can fail returns a `CodeResult`: a
`CodeSuccess` or a `CodeFailure`.

Run `task codes` at the root of the repository to run every check, `task benchmark:barcode` for the
barcodes in simulated photos, and `task benchmark:ring` for the comparison with a QR code.

## License

[MIT](LICENSE)
