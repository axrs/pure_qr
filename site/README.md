# pure_qr site

A web page that makes styled QR codes with [pure_qr](..). It runs in the browser, so nothing that a person types
leaves the page:

- **Content:** a link, text, a Wi-Fi network, a contact, an email, an SMS, a call, a WhatsApp chat, a map position or
  a calendar event, with the helpers of `QrPayload`.
- **Style:** a preview of the code in each of the `QrStylePresets`. Then change the module shape, the corner shape,
  the module size, the colors, a gradient and the background.
- **Logo and picture:** an image file from the computer, read with a canvas into a `QrImage`.
- **Check:** `QrStyleCheck` reads the code at several sizes, with and without blur, and the page shows its warnings.
- **Download:** SVG from `QrSvg`, or PNG from `QrPng` at 512 to 4096 pixels.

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

Upload these files of `site/build` to the same folder: `index.html`, `styles.css`, `main.dart.js` (about 310 KB),
`favicon.svg` and `apple-touch-icon.png`. Do not upload `main.dart.js.deps` and `main.dart.js.map`: they show the
paths and the source of the build.

## Code

| File | What it has |
|---|---|
| `lib/src/content.dart` | The kinds of content, their fields and their example values |
| `lib/src/design.dart` | The choices of the user, the style that they make, and the SVG, PNG and check of the code |
| `web/main.dart` | The controls of the page |
| `web/index.html`, `web/styles.css` | The page |
| `web/favicon.svg`, `web/apple-touch-icon.png` | The icon of the page, and the same icon as a PNG file for iOS |
