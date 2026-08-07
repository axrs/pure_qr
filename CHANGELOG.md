## 1.1.0

- Added multi-QR detection: `QrDecoder.decodeMulti` decodes every QR code in an image, with
  exhaustive finder-pattern scanning (`Detector.findFinderMulti`, `Detector.detectMulti`),
  decode-validated trio grouping, reflectance-reversal fallback, and a despeckle fallback for
  noisy inputs.

## 1.0.0

- Initial version.
