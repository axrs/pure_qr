# MaxiCode

`encodeMaxiCode` and `MaxiCodeDecoder` generate and read MaxiCodes, from the standard ISO/IEC 16023. UPS uses them on parcels.
The modules are hexagons, and there are three rings in the middle. The format is standard, but no test used a phone or a
scanner.

- **Size:** there is only one size, with 33 rows of 29 or 30 modules. On paper it is approximately 28 x 27 mm.
- **Text:** a maximum of 93 capitals or 138 digits. The characters of Latin-1 need no mark. The encoder writes each other text
  in UTF-8 with the mark for UTF-8.
- **Carrier:** `MaxiCodeCarrier` has the postal code, the number of the country and the service of a parcel. A code with a
  carrier has a maximum of 84 capitals. The part with the carrier is near the rings, and it has its own error correction.
- **Error correction:** a decoder can repair approximately 15% of the words. With `isStrong: true` it is approximately 20%,
  and the maximum is 77 capitals. A strong code cannot have a carrier.
- **Pixels:** use 6 pixels or more for each module in `toImage` and `toBitmap`, because a hexagon needs more pixels than a
  square. `toSvg` has exact hexagons.
- **UPS:** the text of a real label has the format `[)>`, `\u001E01\u001D96`, and more fields. The encoder writes this text, but it
  does not make it or examine it.

## Limits

- The three rings must be visible. The decoder does not find a code with a damaged center.
- Bent paper stops the decoder.
- It does not read a mirrored code, or light modules on a dark background.
- It does not read the mode 6, which is for the configuration of a scanner, or join the parts of a text that is in more than
  one code.
- If the outer part has too much damage, the decoder gives no result, also if the carrier is correct.
- A photo of a monitor can have thousands of patterns that are almost rings. The slowest of the real photos needed 2.6
  seconds, with 6 decoders at the same time.

## How the decoder works

1. It looks for lines with 6 dark and 5 light parts, as through the center of the three rings.
2. It measures the edge of the largest ring in 48 directions. The ellipse through these points gives the size and the tilt.
3. It compares the 20 modules with a fixed color around the rings with the image, for 180 turns of the code.
4. It fits a grid to the modules near the rings, and then to a larger area, until the grid has the full code.
5. It measures the edge between each pair of modules with different colors, and calculates the perspective from all of them.
6. It reads the words, and the error correction repairs them. Two words for the error correction must stay, because the text
   could be wrong without them.

## Results

- **Encoder:** the modules are identical with those of 4 codes from the tests of the independent encoder
  [Zint](https://github.com/zint/zint), for the modes 2, 3, 4 and 5.
- **False reads:** 0 in 536 real photos with QR codes, and 0 wrong texts in all the simulated photos.

No test uses a photo of a printed MaxiCode. The table has the part of simulated photos that the decoder read, with 12 photos for
each value. The codes have the same text with 86 characters and the same area of paper.

| Condition | MaxiCode | Data Matrix | Aztec |
|---|---:|---:|---:|
| Side of 65 pixels | 100% | 100% | 25% |
| Side of 55 pixels | 92% | 75% | 0% |
| Blur with a sigma of 3 pixels | 100% | 100% | 100% |
| Blur with a sigma of 4 pixels | 0% | 0% | 0% |
| Noise with a sigma of 110 | 100% | 42% | 42% |
| Tilt of 72° | 100% | 75% | 0% |
| Bend of 30° | 42% | 8% | 100% |
| Bend of 60° | 0% | 0% | 0% |
| White sticker with 30% of the side | 83% | 100% | 83% |
| White sticker with 50% of the side | 8% | 8% | 50% |
| Corner with 50% of the side missing | 75% | 50% | 100% |
| 3 scratches | 92% | 50% | 75% |
| 5 scratches | 8% | 0% | 25% |
| Dirt on 4% of the area | 83% | 58% | 75% |
| Dirt on 8% of the area | 0% | 0% | 58% |
| Dark table with no border | 100% | 100% | 100% |
| **All 684 photos** | **430** | **380** | **411** |

A decode of a photo that the decoder can read needs 30 to 130 ms for most conditions. If it cannot read a code, it can need 0.6 seconds.

To measure this on your computer, run `task benchmark:matrix -- --codes=MaxiCode --photos=12`.
