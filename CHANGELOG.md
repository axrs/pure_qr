## 2.3.0

- feature: search an image with no code in less time, and read the same codes
- feature: add QrVideoDecoder, which decodes 1080p video at up to 60 frames per second
- feature: skip the parts of an image with no contrast in the slow searches
- feature: stop the slow searches of a video frame when its time is over

## 2.2.0

- feature: generate and read Micro QR and rMQR codes
- fix: read the brightness on the web as on the other platforms
- feature: decode faster, and read the same codes
- feature: give QR codes the same corners, images and SVG as the other codes

## 2.1.0

- feature: add the morse style, and a Christmas style with a center picture
- feature: add four more Christmas styles
- feature: add five Easter styles
- feature: add five Halloween styles

## 2.0.0

- feature: stride-aware image access
- feature: Isolate Worker
- feature: Add reusable buffer state
- feature: Optionally return the image as part of the request
- fix: close the receive port when a worker is disposed
- fix: build the Galois field tables when assertions are off
- fix: stop an image at an angle from throwing an Error
- fix: complete a request to a disposed worker with an Exception
- fix: count the dark pixels of a full word correctly in popcnt
- feature: create the code words of a code without a string of bits
- feature: compare the masks of a code 32 modules at a time
- fix: ignore the bytes after the last pixel of an image
- fix: read two codes with noise when decodeMulti has a state
- fix: throw an Exception for a value that is not alphanumeric
- feature: decode large codes in less than half of the time
- fix: ignore the pixels from before a reset in popcnt
- feature: add QrCodec, which a test can replace
- feature: let decodeMulti stop at the first code or return codes with the same text
- feature: read large, tilted, pale and close codes with decodeMulti
- feature: read large codes on paper that is not flat with decodeMulti
- feature: read bent codes and codes with two finder patterns with decodeMulti
- feature: read blurred, very small and dark codes with decodeMulti
- fix: do not return an empty text for an image without a code
- feature: decode in half of the time and encode large codes in two thirds
- feature: use less time for the masks and for the conversion to black and white
- feature: encode small codes in less time
- feature: read codes that a camera sees from a steeper angle
- fix!: rename Size and Point to names that do not clash with Flutter
- feature: read an image with thousands of codes in a tenth of the time
- fix!: stop exporting the low-level parts of the encoder and decoder
- feature: add QrResult, a success or a failure with its cause
- feature!: decode with one method that returns a QrResult of the codes
- feature!: return a QrResult when a code or a bitmap is made
- fix: reject false finder trios in noisy frames before the slow sampling
- fix: read finder patterns drawn as a planet or as bars with open corners
- feature: add QrPayload for Wi-Fi, messages, calls, contacts and events
- feature!: return a QrSymbol with the role of each module from encodeQR
- feature: add QrDrawing, a code as layers of paths, and QrSvg to write it
- feature: add QrStyle with module shapes, finder shapes and gradients
- feature: add QrRaster, which draws a styled code as RGBA pixels
- feature: add QrPng, which writes a styled code or an image as a PNG file
- feature: add QrStyleCheck, which finds what makes a style hard to scan
- feature: add the crayon, circuit, ripple and cross-stitch styles
- fix: give each SVG gradient an identifier from its content
- feature: add QrStylePresets with ten ready-made styles
- feature: add the professional, dev, fun, blueprint and confetti presets
- feature: add five module shapes and five finder shapes
- feature: give the five newest presets their own module and finder shapes
- feature: add QrLogo, a picture in the middle of a styled code
- feature: add QrPicture, a picture that shows through a styled code
- fix: read the dev preset and pixel finders at every size

## 1.0.0

- Initial version ported from Paul Millr's QR and Koji Wakamiya's Yomu.
- Support for decoding multiple QR codes in an image.
- Decoded QR Code information including bounding box, finder points, version, size, error correction
  level, mask, and module size.
