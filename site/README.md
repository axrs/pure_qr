# pure_qr site

A web page that makes styled QR codes with [pure_qr](..), and reads codes with the camera. It runs in the browser, so
nothing that a person types and no picture of the camera leaves the page:

- **Content:** a link, text, a Wi-Fi network, a contact, an email, an SMS, a call, a WhatsApp chat, a map position or
  a calendar event, with the helpers of `QrPayload`.
- **Style:** a preview of the code in each of the `QrStylePresets`. Then change the module shape, the corner shape,
  the module size, the colors, a gradient and the background.
- **Logo and picture:** an image file from the computer, read with a canvas into a `QrImage`.
- **Check:** `QrStyleCheck` reads the code at several sizes, with and without blur, and the page shows its warnings.
- **Download:** SVG from `QrSvg`, or PNG from `QrPng` at 512 to 4096 pixels.
- **Scan:** the camera of the device, with a box around each code and a list of the codes below. pure_qr reads the QR
  codes, and [pure_codes](../pure_codes) reads the barcodes, the other 2D codes and the markers. Each group has a switch.
  A web worker decodes the frames, so the page stays fast.

The camera needs a secure address: `https`, or `localhost` for a test. If the browser cannot use a camera, the page shows
a message in place of the controls, and the generator works as usual.

## Build it

The page is pure Dart with [`package:web`](https://pub.dev/packages/web), compiled to JavaScript:

```bash
task site         # format, analyze, test and build
task site:build   # build only
```

Then serve `site/build` with any static web server, for example:

```bash
python -m http.server 8765 --directory site/build
```

Upload these files of `site/build` to the same folder: `index.html`, `styles.css`, `main.dart.js` (about 410 KB),
`worker.dart.js` (about 520 KB, which the browser loads only when the camera starts), `favicon.svg` and
`apple-touch-icon.png`. Do not upload the files that end in `.deps` and `.map`: they show the paths and the source of the
build.

## Code

| File | What it has |
|---|---|
| `lib/src/content.dart` | The kinds of content, their fields and their example values |
| `lib/src/design.dart` | The choices of the user, the style that they make, and the SVG, PNG and check of the code |
| `lib/src/scan.dart` | The search for codes in a frame, and the list of the codes |
| `web/main.dart` | The controls of the generator |
| `web/scanner.dart` | The camera, the boxes and the list on the page |
| `web/worker.dart`, `web/frame_message.dart` | The web worker that decodes the frames, and its messages |
| `web/dom.dart` | Short functions for the elements of the page |
| `web/index.html`, `web/styles.css` | The page |
| `web/favicon.svg`, `web/apple-touch-icon.png` | The icon of the page, and the same icon as a PNG file for iOS |
