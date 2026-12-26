# Aztec codes

`encodeAztec` and `AztecDecoder` generate and read Aztec codes, from the standard ISO/IEC 24778. They are frequent on the
tickets of trains and airlines. The format is standard, but no test used a different decoder or a phone.

- **Size:** from 15 to 151 modules on a side. The encoder uses the smallest one. The largest code has space for 3832 digits,
  3067 capitals or 1910 bytes, with the default error correction.
- **Quiet zone:** the standard needs none. `toImage`, `toSvg` and `toBitmap` add one light module.
- **Error correction:** `minParityPercent` is the smallest part of the code for it, from 5 to 90. The default is 23, as the
  standard recommends. A decoder can repair damage in half of this part.
- **Text:** the encoder writes ASCII with no mark, and each other text in UTF-8 with the mark for UTF-8.

## Limits

- The decoder does not read Aztec Runes, which are codes with only a number from 0 to 255.
- It does not join the parts of a text that is in more than one code.
- FNC1 is the character `\u001D` in the text. The decoder uses the character sets UTF-8 and Latin-1. It reads each other
  character set as one of these two.
- The center of the code must be visible, and the paper must be almost flat.

## How the decoder works

1. It looks for the center: squares in squares, with the same distances on the row, the column and the two diagonals.
2. The edge of a square of the center gives the first perspective of the code.
3. The modules around the center give the orientation, the number of layers and the number of words. They have their own error
   correction.
4. The grid becomes larger in steps. After each step, the decoder moves the corners until the modules are clear. In a large
   code, the lines of the reference grid also help.
5. The error correction repairs the words. If this uses all of its words, the decoder does not give a text, because it could
   be wrong.

## Results

- **Encoder:** the modules are identical with those of the independent package
  [barcode](https://pub.dev/packages/barcode) 2.2.9 for 178 texts with 25 sizes. For the sizes 67 and 131, that package does
  not draw the outer lines of the reference grid. All the other modules are identical.
- **Decoder:** it reads 240 of 240 codes of that package.
- **False reads:** 0 in 562 real photos with QR codes, and 0 wrong texts in all the simulated photos.

No test uses a photo of a printed Aztec code. The table has the part of simulated photos that the decoders read, with 12 photos
for each value. The codes have the same text with 86 characters, almost the same error correction, and the same area of paper.

| Condition | QR (pure_qr) | Aztec |
|---|---:|---:|
| Side of 75 pixels | 92% | 100% |
| Side of 65 pixels | 83% | 25% |
| Blur with a sigma of 3 pixels | 100% | 100% |
| Blur with a sigma of 4 pixels | 0% | 0% |
| Noise with a sigma of 90 | 92% | 83% |
| Tilt of 55° | 100% | 100% |
| Tilt of 65° | 92% | 58% |
| Bend of 30° | 100% | 100% |
| Bend of 60° | 42% | 0% |
| White sticker with 30% of the side | 100% | 83% |
| White sticker with 50% of the side | 33% | 50% |
| Corner with 50% of the side missing | 100% | 100% |
| 2 scratches | 100% | 75% |
| 5 scratches | 8% | 25% |
| Dirt on 8% of the area | 0% | 58% |
| **All 684 photos** | **431** | **411** |

A decode of these photos needs 10 to 100 ms for most conditions, and approximately 300 ms for bent paper.

To measure this on your computer, run `task benchmark:matrix -- --codes=QR,Aztec --photos=12`.
