# Groove Code

An experiment: a code in the shape of a record. One spiral line goes from the rim to the center, and the width of the line carries the data. The web app in this folder makes, prints and scans it. Only this app can read it.

## The four lines

| Line | Bytes | Steps of the width | Distance between two turns, on a disc of 100 mm |
|---|---:|---:|---:|
| Bold | 936 | 2 | 0.67 mm |
| Medium | 4,061 | 4 | 0.44 mm |
| Fine | 7,035 | 4 | 0.36 mm |
| Extra fine | 11,033 | 4 | 0.28 mm |

A disc holds a text with its language, or up to 14 seconds of a voice in the format Opus at 6 kbit/s.

## Printers

Simulated prints and photos, 3 for each cell, with a disc of 1,300 pixels in the photo (`dart run tool/photo_benchmark.dart paper 3`). The ink flows into the paper by an average distance that is different at each dot.

| Printer | Bold | Medium | Fine | Extra fine |
|---|---:|---:|---:|---:|
| 100 mm, 600 dpi, ink 0.01 mm | 3 | 3 | 3 | 3 |
| 100 mm, 600 dpi, ink 0.03 mm | 3 | 3 | 3 | 3 |
| 100 mm, 600 dpi, ink 0.05 mm | 3 | 3 | 0 | 0 |
| 100 mm, 300 dpi, ink 0.03 mm | 3 | 3 | 0 | 0 |
| 100 mm, 300 dpi, ink 0.05 mm | 3 | 3 | 0 | 0 |
| 150 mm, 600 dpi, ink 0.05 mm | 3 | 3 | 3 | 3 |
| 150 mm, 300 dpi, ink 0.03 mm | 3 | 3 | 3 | 3 |
| 150 mm, 300 dpi, ink 0.05 mm | 3 | 3 | 3 | 0 |

No real print and no real camera was measured yet.

## How the reader works

1. Find a dark dot on a light label (`hub_finder.dart`).
2. Fit the camera to the dot and the rim (`disc_pose.dart`).
3. Find the size of the line and its start with the pilots: one cell in 11 has a known width (`turn_finder.dart`).
4. Measure how the paper and the lens bend the disc (`warp.dart`).
5. Learn from the pilots how the blur and the ink change the line, and read each cell (`cell_reader.dart`).
6. Repair the bits with an LDPC code (`ldpc.dart`), and check them with a CRC-32 (`message.dart`).

## Use it

```sh
task groove         # the checks and the build
python -m http.server 8766 --bind 127.0.0.1 --directory groove/build
```

A browser gives the camera and the microphone only to `localhost` or to a page with `https`.
