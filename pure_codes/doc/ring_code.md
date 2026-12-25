# Ring Code

An experimental square code, made to be easier to find and to repair than a QR code. The ideas, the failures and the
reasons are in the [design log](ring_code_notes.md).

![A Ring Code with the address of this repository](images/ring_code.png)

> [!WARNING]
> **A Ring Code is not a QR code.** The camera app of a phone cannot read it; only this package can. Use it where you
> control the two sides, for example in your own app. The format is experimental and can still change.

```dart
import 'package:pure_codes/pure_codes.dart';

void main() {
  final code = encodeRing(text: 'https://github.com/axrs/pure_qr').valueOrNull;
  if (code == null) return;
  print(code.toSvg());

  for (final result in RingDecoder.decode(code.toImage(border: 4)).valueOrNull ?? const <RingResult>[]) {
    print('${result.text} at ${result.corners}');
  }
}
```

## What is different

| | QR code | Ring Code |
|---|---|---|
| Position | 3 finder patterns; most readers need all of them | A dark ring and a light ring; a corner can be missing, and lines can cut them |
| Quiet zone | 4 modules on each side | None on plain paper; 1 module next to a picture or a text |
| Bent paper | Alignment patterns | The data itself: the reader moves the grid until the modules are clear |
| Stains and stickers | Each wrong word costs 2 words of error correction | A blank area shows itself, and costs 1 |
| Blur | – | The rings and the header show the reader how to remove it |
| Orientation and level | 2 copies, near the finder patterns | 1 of 16 modules on each of the 4 sides, compared as a whole |
| Free space | Padding | More error correction |
| Lowercase text and URLs | 8 bits for each character | Approximately 3.5 to 5 bits |
| Mask | The best of 8 | One fixed scrambler |

## Size

The modules on a side with the quiet zone (QR: 4, Ring Code: 1), for medium error correction:

| Text | QR code | Ring Code |
|---|---:|---:|
| `HELLO WORLD 123` | 29 | 24 |
| `https://github.com/axrs/pure_qr` | 37 | 24 |
| `WIFI:T:WPA;S:Blue Heron Cafe;P:latte-and-scones;;` | 41 | 28 |
| A URL with 86 characters | 49 | 34 |
| 87 random characters, which nothing can compress | 49 | 42 |

The largest codes, in bytes that nothing can compress:

| Error correction | QR code (177 + 8 modules) | Ring Code (182 + 2 modules) |
|---|---:|---:|
| low | 2,953 | 3,068 |
| medium | 2,331 | 2,444 |
| quartile | 1,663 | 1,804 |
| high | 1,273 | 1,324 |

## Codes that the reader finds in damaged photos

The part of the photos that `QrDecoder` of pure_qr and `RingDecoder` read. The two codes have the same text, medium error correction
and the **same area of paper**, with the quiet zone. Each value is for all the levels of a condition together, from easy
to impossible, with 18 photos for each level.

| Condition | QR, URL | Ring, URL | QR, random text | Ring, random text |
|---|---:|---:|---:|---:|
| Small: 140 to 55 pixels | 80% | **100%** | 80% | **100%** |
| Blur | 40% | **80%** | 40% | **66%** |
| Noise | 94% | **100%** | 93% | **100%** |
| Tilt: 30° to 72° | 87% | **100%** | 88% | **100%** |
| Bent paper: 30° to 150° | 30% | **39%** | **32%** | 28% |
| White sticker | 69% | **91%** | 68% | **97%** |
| Black sticker | 69% | **96%** | 70% | **97%** |
| Missing corner | 100% | 100% | 100% | 100% |
| Scratches | 55% | **83%** | 55% | **80%** |
| Dirt | 18% | **38%** | 18% | **39%** |
| Black surroundings | 100% | 100% | 100% | 100% |
| Many faults together | 48% | **74%** | 50% | **74%** |
| **All 1026 photos** | 662 | **851** | 667 | **832** |

No reader gave a wrong text. `RingDecoder` also found no code in the 268 photos of BoofCV, which have no Ring Code.

**Read these numbers with care:**

- The photos are **simulated**. There is no test yet with printed codes and a real camera.
- **Bent paper is not better.** For a bend of 30° with the URL, the QR decoder read 100%, and the Ring decoder 94%.
- **It is slower for easy photos:** 10 to 25 ms, and the QR decoder 0.5 to 10 ms. A photo with 12 megapixels and no code
  needs approximately 1 to 5 s.
- This new design has not had the years of use that a QR code has.

To measure this on your computer, run `task benchmark:matrix -- --codes=QR,Ring`, or add `--text=random --photos=18`.

## The format

All the positions are in modules, from the top left corner. `size` is the number of modules on a side: an even number from
22 to 182.

1. **Rings.** The first line of modules on each side is dark, and the second is light.
2. **Header.** 16 modules in the middle of the third line of each side, clockwise from the top. The 64 modules have no
   data to decode. They are 1 of the 16 headers of the size, one for each parity level. The headers come from a
   pseudorandom sequence (`xorshift32`), and each two of them differ in 24 modules or more, in all 8 orientations.
3. **Words.** The other modules have words of 8 bits, in bands of two rows. Each second band goes from right to left.
4. **Scrambler.** A pseudorandom sequence inverts half of the modules of the words. The start value depends on the size.
5. **Error correction.** Reed-Solomon over GF(2^8), with the polynomial of the QR standard. A block has a maximum of 255
   words, and the word `i` is in the block `i % blocks`. In the parity level `n`, `10 + 4n` percent of the words are parity
   words. The levels low, medium, quartile and high of the options are the lowest permitted levels: 3, 7, 11 and 14.
6. **Payload.** 2 bits for the mode, 14 bits for the number of bytes, a CRC-16, and the content. The modes are bytes,
   digits (3 in 10 bits), capitals (2 in 11 bits) and compressed.
7. **Compression.** An arithmetic coder with a mix of 6 context models. The two sides first read the same
   [text](../lib/src/ring/text_primer.dart), which is thus a part of the format.

## How the reader works

```mermaid
flowchart TD
    pixels(["Pixels"]) --> regions["Find the connected dark and light areas"]
    regions --> quad["Put a shape with four sides around each area, and measure its edges"]
    quad --> header["For each size: compare the modules with the 16 headers in 8 orientations"]
    header --> read["Read the modules, and mark the blank areas as erasures"]
    read --> repair{"Repair, and compare the checksum"}
    repair -- Correct --> text(["Text and corners"])
    repair -- "Wrong: remove the blur" --> read
    repair -- "Wrong: move the grid" --> read
    header -- "No code: bend the sides" --> header
    header -- "No code: close the gaps, or use a smaller copy" --> regions
```
