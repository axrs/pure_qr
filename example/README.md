# pure_qr example

A Flutter app for Android that reads QR codes from the camera with [pure_qr](..), and barcodes, 2D codes and markers with
[pure_codes](../pure_codes). It shows what the two decoders can do:

- **Live boxes.** Each code in the camera preview gets a box that turns with the code, and a label with its text. A
  code that the app read before has an orange box.
- **Sweep over many codes.** The cube button opens a mode for a panel, a rack or a shelf with many codes. Move the phone
  over the codes and back: each code keeps its numbered box at its position, and the app adds the codes that it missed
  before. Two labels with the same text get two boxes. A dot at the side of the preview shows where a code outside the
  view is. The mode needs no ARCore. Its limits:
  - The codes must not move. The map is best if they are on one flat surface, or almost.
  - The app cannot read a code in a frame with too much blur, so move slowly. The boxes stay correct.
  - After a fast movement over a surface with no pattern, the boxes can be wrong until the camera sees a known code.
- **30 kinds of code.** "Looks for" on the first screen selects them: the QR code, Micro QR and rMQR, 16 barcodes, 5 other
  2D codes and 6 kinds of camera marker. The app starts with the QR code only, because each kind needs more time for
  a frame. The time of all of them together is too long for a smooth live scan.
- **Captured codes.** A list of each text that the app read, with a search, filters and the number of reads. The detail
  screen shows the image of the result and each field of `QrDecodeResult`. The other kinds have their text and corners.
- **Quick settings.** Change the options while the camera runs: all codes or the first code (`stopAtFirst`), `uniqueOnly`,
  `QrWorker` or the main isolate, the camera resolution, a limit of frames for each second or "Auto", and the
  `QrResultImageMode`.
- **Video mode.** `QrVideoDecoder` needs much less time for each frame. A switch turns it off, and then each frame gets all
  the searches of `QrDecoder.decode`. Compare the two with "Measure" and the statistics. It is only for QR codes.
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

## Build a signed APK

Without a release key, the debug key signs the app. To sign it with a release key, set two environment variables: the path of
the keystore, which has a key with the alias `pure-qr-example`, and its password. Then build for 64-bit phones:

```bash
export PURE_QR_KEYSTORE=/path/to/release.jks PURE_QR_KEYSTORE_PASSWORD=...
flutter build apk --release --target-platform android-arm64
```

`task site:app` then copies the APK to `site/build` with its SHA-256 and SHA-512 digests, and the SHA-256 digest of the
certificate. It refuses an APK that the debug key signed. The page shows the download only if these files are there.

## Code

| File | What it has |
|---|---|
| `lib/src/scan_controller.dart` | The camera, the frame stream and the decodes |
| `lib/src/engine.dart`, `frame.dart` | One frame to `QrImage` and `CodeImage`, and the decode on the main isolate or in the background |
| `lib/src/code_type.dart`, `found_code.dart` | The kinds of code, and one code of any kind in a frame |
| `lib/src/plain_code.dart`, `plain_code_page.dart` | A black and white code of any kind, and its page |
| `lib/src/geometry.dart`, `overlay.dart` | The corners of each code, and the boxes on the preview |
| `lib/src/camera_view.dart`, `camera_switch.dart` | The camera preview, and the one camera that is open at a time |
| `tool/draw_icon.dart` | Draws the icon of the app for Android 7: `dart run tool/draw_icon.dart` |
| `lib/src/sweep/sweep_tracker.dart`, `sweep_map.dart`, `pose_fit.dart` | The position of the camera in a sweep, and the position of each code |
| `lib/src/sweep/motion.dart`, `phone_motion.dart`, `PhoneMotion.kt` | The movement from the pictures, and the turn from the gyroscope |
| `lib/src/sweep/sweep_page.dart`, `sweep_overlay.dart`, `lens.dart`, `space.dart` | The screen of the sweep, its boxes, and the geometry |
| `lib/src/settings.dart`, `settings_sheet.dart` | The settings and their bottom sheet |
| `lib/src/timing.dart` | The test frames and the measurement of the decode time for each resolution |
| `lib/src/design.dart`, `samples.dart`, `create_page.dart` | The content and the style of a new code, the sample logo, picture and shapes, and the create page |
| `lib/src/captured.dart`, `results_page.dart`, `detail_page.dart` | The captured codes and their screens |
| `lib/src/stats.dart`, `stats_page.dart` | The statistics and their screen |

`task example` in the root folder checks the format, the analysis and the tests.
