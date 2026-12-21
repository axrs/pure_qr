# pure_qr example

A Flutter app for Android that reads QR codes from the camera with [pure_qr](..). It shows what the decoder can do:

- **Live boxes.** Each code in the camera preview gets a box that turns with the code, and a label with its text. A
  code that the app read before has an orange box.
- **Captured codes.** A list of each text that the app read, with a search, filters and the number of reads. The detail
  screen shows the image of the result and each field of `QrDecodeResult`.
- **Quick settings.** Change the options while the camera runs: all codes or the first code (`stopAtFirst`), `uniqueOnly`,
  `QrWorker` or the main isolate, the camera resolution, a limit of frames for each second, and the
  `QrResultImageMode`.
- **Statistics.** The median and the 95th percentile of the decode time, the frames for each second, the codes in each
  frame, and a table to compare runs with different settings.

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
| `lib/src/engine.dart`, `frame.dart` | One frame to `QrImage`, and the decode on the main isolate or a `QrWorker` |
| `lib/src/geometry.dart`, `overlay.dart` | The corners of each code, and the boxes on the preview |
| `lib/src/settings.dart`, `settings_sheet.dart` | The settings and their bottom sheet |
| `lib/src/captured.dart`, `results_page.dart`, `detail_page.dart` | The captured codes and their screens |
| `lib/src/stats.dart`, `stats_page.dart` | The statistics and their screen |

`task example` in the root folder checks the format, the analysis and the tests.
