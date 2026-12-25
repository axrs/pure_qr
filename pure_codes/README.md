# pure_codes

Generates 2D codes and reads them from raw pixels, in pure Dart with **zero dependencies**. The package has the codes that
are not QR codes. For QR codes, use [pure_qr](../README.md): the two packages are isolated, and neither needs the other.

| Code | Generate | Read | Status |
|---|---|---|---|
| [Ring Code](doc/ring_code.md) | `encodeRing` | `RingDecoder` | Experimental: the format can still change |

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
| `lib/src/core/` | The parts that each code can use: the image, the result, the bitmap, the threshold, the perspective and Reed-Solomon |
| `lib/src/ring/` | The Ring Code |

A new code gets its own folder in `lib/src`, next to `ring`. The rules are the same as for pure_qr: see
[AGENTS.md](../AGENTS.md) and [GUIDELINES.md](../GUIDELINES.md). A public operation that can fail returns a `CodeResult`: a
`CodeSuccess` or a `CodeFailure`.

Run `task codes` at the root of the repository to run every check, and `task benchmark:ring` for the comparison with a QR
code.

## License

[MIT](LICENSE)
