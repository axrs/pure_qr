# Barcodes

`encodeBarcode` and `BarcodeDecoder` generate and read these formats:

| `BarcodeFormat` | Text | Use |
|---|---|---|
| `code128` | ASCII, with the control characters | Parcels, stock and documents |
| `gs1128` | ASCII, with GS1 application identifiers | Labels of parcels and pallets |
| `ean13` | 13 digits | Products |
| `ean8` | 8 digits | Small products |
| `upcA` | 12 digits | Products in North America |
| `upcE` | 8 digits, the first is 0 or 1 | Small products in North America |
| `code39` | Digits, capitals, the space and `-.$/+%` | Industry, badges and car parts |
| `code93` | ASCII, with the control characters | Mail in Canada, electronics |
| `itf14` | 14 digits | Boxes with products |
| `itf` | An even number of digits | Stock and older systems |
| `codabar` | Digits and `-$:/.+` between two letters A to D | Libraries, blood banks and parcels |
| `dataBar` | 14 digits | Fruit, vegetables and small products |
| `dataBarExpanded` | Letters, digits and marks, with GS1 application identifiers | Products with a weight, a date or a batch |
| `dataBarStacked` | 14 digits | Fruit and vegetables: a GS1 DataBar in two rows |
| `dataBarExpandedStacked` | As `dataBarExpanded` | The same data in two or more rows, for a narrow label |
| `pharmacode` | A number from 3 to 131070 | Packages of medicines, for the packing machine |

- **Check digit:** the last digit of the EAN, UPC, ITF-14 and GS1 DataBar formats. `encodeBarcode` adds it if the text does not have it, and
  fails if it is wrong.
- **GS1-128:** write the application identifiers with no brackets, for example `0109506000134352` and then `21AB12`. Put the
  character `\u001D` after an element with a variable length, if another element follows it. The package does not examine the
  identifiers.
- **No check digit:** Code 39, Codabar and Interleaved 2 of 5 (`itf`) have none, so the decoder must read the same text on 3 lines
  and not on 2. Prefer a different format, or put a check digit in the text yourself.
- **Interleaved 2 of 5:** a number with an odd number of digits gets a 0 before the first one. An `itf` with 14 digits and a
  correct check digit is an `itf14` for the decoder, if `formats` has it.
- **Codabar:** the letters at the ends are a part of the text. Without them, the encoder adds an A at the two ends.
- **GS1 DataBar Expanded:** write the text as for a GS1-128. The encoder uses the short forms of the standard for a product with
  a weight, a date or a price. A code has space for 74 digits or approximately 41 letters.
- **GS1 DataBar** needs no quiet zone, and a height of 33 modules. `toImage(height: 13)` gives the smaller form that is known as
  GS1 DataBar Truncated.
- **Stacked GS1 DataBar:** `height` is the height of the whole code. A `dataBarStacked` with a height of less than 30 modules
  has the small form of the standard, for example 13 modules. With a larger height, for example 69, it has the form that a
  scanner can read at any angle (Stacked Omnidirectional). **Use the high form if there is space.** An expanded code has 2
  finder patterns in each row, and the decoder also reads a different number.
- **Pharmacode** is a number in thin and wide bars, with no start, no end and no check. A row of printed lines can look the same, so
  **the decoder looks for it only if `formats` has it**: it is not in `BarcodeFormat.defaults`, `CodeFormat.barcodes` or
  `CodeFormat.all`. From the other side, the same bars are a different number. The decoder reads from left to right, or from
  top to bottom, so keep the package upright. It reads numbers from 15, which have 4 bars or more.
- **UPC-A and EAN-13:** a UPC-A has the same bars as an EAN-13 that starts with 0. The decoder gives a UPC-A, or an EAN-13
  if `formats` does not have `upcA`.

## Text below the bars

`toSvg`, `toImage` and `toBitmap` draw only the bars, unless you ask for the text:

```dart
final product = encodeBarcode(text: '400638133393', format: .ean13).valueOrNull;
product?.toSvg(showText: true); // 4 006381 333931, with each digit below its bars

final parcel = encodeBarcode(text: '010950600013435210ABC', format: .gs1128).valueOrNull;
parcel?.toSvg(label: '(01)09506000134352(10)ABC'); // a different text
```

- **EAN and UPC:** the digits include the check digit. The bars at the start, in the middle and at the end are longer, as the
  standard shows. A digit at the side needs a quiet zone of 8 modules, so a smaller `quietZone` becomes 8.
- **Other formats:** the text is in the middle. A long text has more than one line. A control character is a space.
- **`label`:** any other text, for example the brackets of a GS1-128 or the name of an item. The bars do not change.
- The text makes the image higher, by 9 modules for EAN and UPC, and by 12 for one line of the other formats. `height` is the
  height of the bars.
- The package has its own font of lines, so the drawing looks the same on each device. The font has the characters of ASCII. A
  different character is a question mark.

## Limits

- The package does not have the GS1 DataBar Limited, or the Pharmacode with two tracks.
- A line must go through a full row of a stacked code. The small form has low rows, so the decoder reads it only if the code is
  almost straight in the image.
- The package has no postal codes such as the Intelligent Mail or the KIX: each is for the mail of one country.
- The decoder does not read light bars on a dark background, the small codes with 2 or 5 digits next to an EAN, or a Code 128
  with the functions FNC2, FNC3 or FNC4.
- The decoder does not read a Codabar with less than 3 characters between its letters, or an `itf` with less than 6 digits.
- Some digits of an `itf` look like its end, so a line through only a part of the bars can give a shorter number. The decoder
  removes such a number if it also reads the full one.
- A Code 39 has only its own characters. The decoder does not change pairs such as `+A` to the letter `a`, which some systems use.
- The encoder does not draw the frame that some printers need around an ITF-14.
- UPC-E and EAN-8 are short, so a wrong read is more probable than with the other formats. If you know the format, give it in
  `formats`.
- If the right half of an EAN-13 is not visible, the left half can look like a UPC-E.

## How the decoder works

1. It reads the brightness on lines through the image in 12 directions. A line can read a code if it goes through all the
   bars, so the direction does not have to be exact.
2. An edge of a bar is in the middle between a dark and a light extreme.
3. It compares the widths of the bars and spaces with those of the characters. The bars at the start of a code show how much
   wider the ink made them.
4. The check digit or the check symbol must be correct, and two lines or more must give the same text. A format without a check
   digit needs three lines, and also the `dataBar`, because its check is weak.
   For a stacked GS1 DataBar, it reads each row, and then finds the rows whose check agrees. A Pharmacode needs more lines, and
   its bars must be long, straight and parallel.
5. If no code is clear, it does this again with less noise and with the blur removed.

## Results

The part of the simulated photos that `BarcodeDecoder` reads. Each value is for 12 photos with a random turn. The bars are 3
pixels for each module, if the table does not give a different size. The Code 128 has 18 characters, the
Code 39 and the Code 93 have 9 and 11, and the Codabar has 5 between its letters. The DataBar Expanded has a product and a weight.

| Condition | Code 128 | EAN-13 | Code 39 | Code 93 | ITF-14 | Codabar | DataBar | DataBar Expanded |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 1.25 pixels for each module | 100% | 100% | 100% | 58% | 100% | 100% | 100% | 100% |
| 1 pixel for each module | 50% | 67% | 42% | 42% | 67% | 92% | 75% | 50% |
| Blur with a sigma of 0.6 modules | 100% | 100% | 100% | 100% | 100% | 100% | 100% | 100% |
| Blur with a sigma of 0.8 modules | 0% | 0% | 0% | 0% | 0% | 0% | 0% | 0% |
| Noise with a sigma of 30 | 100% | 100% | 100% | 100% | 100% | 100% | 100% | 100% |
| Noise with a sigma of 45 | 83% | 100% | 100% | 100% | 100% | 100% | 100% | 92% |
| Tilt of 65° | 100% | 100% | 100% | 83% | 100% | 100% | 100% | 100% |
| Tilt of 72° | 50% | 58% | 42% | 50% | 67% | 67% | 42% | 50% |
| Bend of 60° | 100% | 100% | 100% | 100% | 100% | 100% | 67% | 100% |
| Bend of 90° | 100% | 25% | 83% | 100% | 75% | 50% | 0% | 8% |
| Sticker with 30% of the width | 92% | 100% | 92% | 100% | 100% | 92% | 92% | 92% |
| Sticker with 50% of the width | 42% | 42% | 25% | 42% | 42% | 33% | 33% | 42% |
| 2 scratches | 83% | 92% | 83% | 75% | 100% | 100% | 100% | 100% |
| 4 scratches | 8% | 92% | 0% | 25% | 83% | 100% | 83% | 58% |

In all the 3744 photos, 5 texts were wrong. Three of them were an ITF-14 with a half that was not visible, and the decoder read the
other half as a short Interleaved 2 of 5. **If you do not need `itf`, do not put it in `formats`.** The other
two were a UPC-E that the decoder found in a DataBar Expanded with a bend of 90°. No other format gave a wrong text.

The same photos of the later formats:

| Condition | DataBar Stacked | DataBar Expanded Stacked | Pharmacode |
|---|---:|---:|---:|
| 1.25 pixels for each module | 25% | 92% | 100% |
| 1 pixel for each module | 33% | 42% | 92% |
| Blur with a sigma of 0.6 modules | 75% | 0% | 100% |
| Blur with a sigma of 0.8 modules | 0% | 0% | 92% |
| Noise with a sigma of 30 | 100% | 100% | 100% |
| Noise with a sigma of 45 | 75% | 58% | 100% |
| Tilt of 65° | 25% | 25% | 50% |
| Tilt of 72° | 8% | 0% | 17% |
| Bend of 60° | 17% | 58% | 25% |
| Bend of 90° | 0% | 0% | 0% |
| Sticker with 30% of the width | 0% | 25% | 25% |
| 2 scratches | 75% | 83% | 100% |
| 4 scratches | 50% | 50% | 67% |

- **Stacked GS1 DataBar:** each row must be visible, so damage has a larger effect than on one high row. No text was wrong.
- **Pharmacode:** the photos had 160 wrong numbers, most of them from a code with a hidden or damaged part: the rest is then a
  shorter number, and there is no check that shows it. The number of a code that is upside down counts as correct here. In 562
  real photos with no Pharmacode, the decoder found one in 22 of them (4%).

**GS1 DataBar:** the modules are identical with those of 13 published examples, from the standard ISO/IEC 24724, the GS1 General
Specifications and the tests of the generator Zint. They do not include a price, or a text with small letters: for these, only
this encoder and this decoder agree with each other.

The stacked forms are identical with 21 published examples, row for row, and the decoder reads all of them.

**Real photos:** the 562 images of BoofCV are for QR codes, but some of them also show a product. The decoder found a barcode
in 5 of them: a UPC-A on a box, and the same UPC-E on a can in 4 photos. In the two photos that a person examined, one of each
code, the text agrees with the printed digits. Nobody counted the barcodes that the decoder did not find. There is no test
yet with real photos of the other formats. The stacked GS1 DataBar gave no wrong read in these photos.

**Time:** approximately 50 ms for a photo with 0.9 megapixels and a clear code. For the images of BoofCV, which have up to
12 megapixels, the middle value was 0.6 s and the largest 4.8 s, with 12 images at the same time and 6 formats. Seven
more formats came after this measurement. With all the 13 formats, the middle value is 1.0 s and the largest 8.6 s. An image with no clear code
needs the most time. The two stacked formats make a scan of these images with all the formats approximately 30% slower. If you do
not need them, give the other formats in `formats`.

To measure this on your computer, run `task benchmark:barcode`.
