# Data Matrix

`encodeDataMatrix` and `DataMatrixDecoder` generate and read Data Matrix codes (ECC 200), from the standard ISO/IEC 16022.
They are frequent on medicine, electronics and small machine parts. The format is standard, but no test used a phone or a
scanner.

- **Size:** a square with 10 to 144 modules on a side, or with `shape: .rectangle` one of the 6 rectangles from 8 x 18 to
  16 x 48. The encoder uses the smallest one. The largest code has space for 3116 digits, 2335 capitals or 1552 bytes of UTF-8.
- **Quiet zone:** the standard needs one light module. `toImage`, `toSvg` and `toBitmap` add it.
- **Error correction:** each size has a fixed quantity. A decoder can repair damage in 14% to 39% of the words, with more in
  the small sizes.
- **Text:** the encoder writes ASCII with no mark, and each other text in UTF-8 with the mark for UTF-8.
- **GS1 data:** use `isGs1: true` for a GS1 DataMatrix, as on a package of medicine. Write the application identifiers without
  brackets, and the character `\u001D` after an element with a variable length. The encoder does not examine the identifiers.
  The result of the decoder has the same `isGs1`.

## Limits

- The two solid lines of the code must be visible and almost straight. Dirt on them, or bent paper, stops the decoder.
- The decoder does not read the old codes ECC 000 to 140, or the long rectangles of the extension DMRE.
- It does not join the parts of a text that is in more than one code.
- The decoder uses the character sets UTF-8 and Latin-1. It reads each other character set as one of these two.

## How the decoder works

1. It looks for a dark or light shape with two solid lines that meet in a corner. The width of the lines is the size of a
   module.
2. It turns a line around the end of each solid line until the line goes through the most modules with alternate colors. This
   gives the two dotted sides, and the fourth corner.
3. It compares the lines of all 30 sizes with the image, also as in a mirror.
4. It moves the corners until the modules are clear, and reads the words.
5. The error correction repairs the words. If this uses all of its words, the decoder does not give a text, because it could
   be wrong.

## Results

- **Encoder:** the modules are identical with those of the independent package
  [barcode](https://pub.dev/packages/barcode) 2.2.9 for 23 of the 24 squares. For the size 144, the two packages put the words
  for the error correction in a different order. This decoder reads both. No independent encoder tested the rectangles.
- **Decoder:** it reads 100 of 100 codes of that package, with 24 sizes.
- **False reads:** 0 in 562 real photos with QR codes, and 0 wrong texts in all the simulated photos.

No test uses a photo of a printed Data Matrix. The table has the part of simulated photos that the decoder read, with 12 photos
for each value. The codes have the same text with 86 characters and the same area of paper as in the
[table for Aztec](aztec.md#results).

| Condition | Data Matrix |
|---|---:|
| Side of 65 pixels | 100% |
| Side of 55 pixels | 75% |
| Blur with a sigma of 3 pixels | 100% |
| Blur with a sigma of 4 pixels | 0% |
| Noise with a sigma of 90 | 50% |
| Tilt of 55° | 100% |
| Tilt of 65° | 83% |
| Bend of 30° | 8% |
| White sticker with 30% of the side | 100% |
| White sticker with 50% of the side | 8% |
| Corner with 50% of the side missing | 50% |
| 2 scratches | 83% |
| 5 scratches | 0% |
| Dirt on 4% of the area | 58% |
| Dirt on 8% of the area | 0% |
| Dark table with no border | 100% |
| **All 684 photos** | **380** |

A decode of these photos needs 40 to 290 ms.

To measure this on your computer, run `task benchmark:matrix -- --codes=DataMatrix --photos=12`.
