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

- **Check digit:** the last digit of the EAN and UPC formats. `encodeBarcode` adds it if the text does not have it, and
  fails if it is wrong.
- **GS1-128:** write the application identifiers with no brackets, for example `0109506000134352` and then `21AB12`. Put the
  character `\u001D` after an element with a variable length, if another element follows it. The package does not examine the
  identifiers.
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

- The decoder does not read light bars on a dark background, the small codes with 2 or 5 digits next to an EAN, or a Code 128
  with the functions FNC2, FNC3 or FNC4.
- UPC-E and EAN-8 are short, so a wrong read is more probable than with the other formats. If you know the format, give it in
  `formats`.
- If the right half of an EAN-13 is not visible, the left half can look like a UPC-E.

## How the decoder works

1. It reads the brightness on lines through the image in 12 directions. A line can read a code if it goes through all the
   bars, so the direction does not have to be exact.
2. An edge of a bar is in the middle between a dark and a light extreme.
3. It compares the widths of the bars and spaces with those of the characters. The bars at the start of a code show how much
   wider the ink made them.
4. The check digit or the check symbol must be correct, and two lines or more must give the same text.
5. If no code is clear, it does this again with less noise and with the blur removed.

## Results

The part of the simulated photos that `BarcodeDecoder` reads. Each value is for 12 photos with a random turn. The bars are 3
pixels for each module, if the table does not give a different size. The Code 128 has 18 characters.

| Condition | Code 128 | EAN-13 |
|---|---:|---:|
| 1.25 pixels for each module | 100% | 100% |
| 1 pixel for each module | 50% | 67% |
| Blur with a sigma of 0.6 modules | 100% | 100% |
| Blur with a sigma of 0.8 modules | 0% | 0% |
| Noise with a sigma of 30 | 100% | 100% |
| Tilt of 65° | 100% | 100% |
| Tilt of 72° | 50% | 58% |
| Bend of 60° | 100% | 100% |
| Bend of 90° | 100% | 25% |
| Sticker with 30% of the width | 92% | 100% |
| Sticker with 50% of the width | 42% | 42% |
| 2 scratches | 83% | 92% |
| 4 scratches | 8% | 92% |

No text was wrong in all the 936 photos.

**Real photos:** the 562 images of BoofCV are for QR codes, but some of them also show a product. The decoder found a barcode
in 5 of them: a UPC-A on a box, and the same UPC-E on a can in 4 photos. In the two photos that a person examined, one of each
code, the text agrees with the printed digits. Nobody counted the barcodes that the decoder did not find. There is no test
yet with real photos of a Code 128, an EAN-13 or an EAN-8.

**Time:** approximately 50 ms for a photo with 0.9 megapixels and a clear code. For the images of BoofCV, which have up to
12 megapixels, the middle value was 0.6 s and the largest 4.8 s, with 12 images at the same time. An image with no clear code
needs the most time.

To measure this on your computer, run `task benchmark:barcode`.
