# pure_qr example

A Flutter app for Android that reads QR codes from the camera with [pure_qr](..), and barcodes, 2D codes and markers with
[pure_codes](../pure_codes). It shows what the two decoders can do:

- **Live boxes.** Each code in the camera preview gets a box that turns with the code, and a label with its text. A
  code that the app read before has an orange box.
- **30 kinds of code.** "Looks for" on the first screen selects them: the QR code, Micro QR and rMQR, 16 barcodes, 5 other
  2D codes and 6 kinds of camera marker. The app starts with the QR code only, because each kind needs more time for
  a frame. The time of all of them together is too long for a smooth live scan.
- **Captured codes.** A list of each text that the app read, with a search, filters and the number of reads. The detail
  screen shows the image of the result and each field of `QrDecodeResult`. The other kinds have their text and corners.
- **Quick settings.** Change the options while the camera runs: all codes or the first code (`stopAtFirst`), `uniqueOnly`,
  `QrWorker` or the main isolate, the camera resolution, a limit of frames for each second or "Auto", and the
  `QrResultImageMode`.
- **Decode time for each resolution.** "Measure" in the settings decodes a test frame at 480p, 720p, 1080p and 12 MP
  on the phone, and shows the time and the frame rate that it allows. Use it to choose the resolution and the limit of
  frames. "Auto" decodes the next frame as soon as the last decode ends.
- **Statistics.** The median and the 95th percentile of the decode time, the frames for each second, the codes in each
  frame, and a table to compare runs with different settings.
- **Create any kind of code.** The barcode button opens a page that makes a black and white code of each of the 30 kinds.
  Each kind starts with an example text. A barcode can have its text below the bars. The page copies the SVG, and a
  button lets the camera look for the kind.
- **Create a styled QR code.** The QR button opens a page that makes a styled code:
  - **Content:** text, Wi-Fi, a call, an SMS, an email, WhatsApp, a location, a contact or an event, with the helpers
    of `QrPayload`. Each kind starts with example values.
  - **Theme:** a thumbnail of your code in each of the `QrStylePresets`.
  - **Style:** change the module shape, the finder shape, the module size and the colors of the theme. Each shape has a
    sample.
  - **Extras:** the error correction level, a sample `QrLogo` and a sample `QrPicture`.

  The page shows the code from `QrPng` and the warnings of `QrStyleCheck`, and copies the text or the SVG of
  `QrSvg`. It makes them in background isolates.

The app gives the brightness plane of each camera frame to `QrImage` as `ImageFormat.grayscale`, with the
`bytesPerRow` of the camera. It does not convert the colors.

## Run it

Connect an Android device with USB debugging, then:

```bash
cd example
flutter run --release
```

Use `--release` to see the real speed. A debug build is much slower.

## Code

| File | What it has |
|---|---|
| `lib/src/scan_controller.dart` | The camera, the frame stream and the decodes |
| `lib/src/engine.dart`, `frame.dart` | One frame to `QrImage` and `CodeImage`, and the decode on the main isolate or in the background |
| `lib/src/code_type.dart`, `found_code.dart` | The kinds of code, and one code of any kind in a frame |
| `lib/src/plain_code.dart`, `plain_code_page.dart` | A black and white code of any kind, and its page |
| `lib/src/geometry.dart`, `overlay.dart` | The corners of each code, and the boxes on the preview |
| `lib/src/settings.dart`, `settings_sheet.dart` | The settings and their bottom sheet |
| `lib/src/timing.dart` | The test frames and the measurement of the decode time for each resolution |
| `lib/src/design.dart`, `samples.dart`, `create_page.dart` | The content and the style of a new code, the sample logo, picture and shapes, and the create page |
| `lib/src/captured.dart`, `results_page.dart`, `detail_page.dart` | The captured codes and their screens |
| `lib/src/stats.dart`, `stats_page.dart` | The statistics and their screen |

`task example` in the root folder checks the format, the analysis and the tests.
